# frozen_string_literal: true

module QueryGuard
  module Migrations
    # Detects risky patterns in Rails migration files.
    # Uses pragmatic line-by-line analysis and returns structured finding data.
    class MigrationRiskDetectors
      # Entry point: run all detectors and return array of risk hashes
      def self.detect_risks(migration_content, migration_name)
        risks = []

        risks.concat(detect_unsafe_index_additions(migration_content, migration_name))
        risks.concat(detect_concurrent_index_without_disable_ddl(migration_content, migration_name))
        risks.concat(detect_table_locking_operations(migration_content, migration_name))
        risks.concat(detect_non_null_additions(migration_content, migration_name))
        risks.concat(detect_full_table_updates(migration_content, migration_name))
        risks.concat(detect_data_backfill_in_migration(migration_content, migration_name))
        risks.concat(detect_unsafe_raw_sql(migration_content, migration_name))

        risks
      end

      private_class_method def self.detect_unsafe_index_additions(content, migration_name)
        risks = []
        lines = content.lines

        lines.each_with_index do |line, index|
          next if line.strip.start_with?("#")
          next unless line.include?("add_index")

          unless line.include?("algorithm: :concurrently") || line.include?("algorithm: :concurrent")
            risks << {
              type: :index_not_concurrent,
              severity: :error,
              line_number: index + 1,
              migration_name: migration_name,
              title: "Index Addition Without CONCURRENTLY",
              description: "Adding an index locks the table. Use algorithm: :concurrently for PostgreSQL.",
              message: "add_index without algorithm: :concurrently",
              recommendation: "Add algorithm: :concurrently to allow concurrent queries during index creation",
              metadata: { operation: "add_index", risk_level: :high, locking: true }
            }
          end
        end

        risks
      end

      private_class_method def self.detect_concurrent_index_without_disable_ddl(content, migration_name)
        return [] unless content.include?("algorithm: :concurrently")

        lines = content.lines
        has_disable = lines.any? { |l| l.strip.start_with?("disable_ddl_transaction!") }
        return [] if has_disable

        # Find first add_index line to report location
        index = lines.find_index { |l| l.include?("add_index") } || 0

        [
          {
            type: :concurrent_index_without_disable_ddl,
            severity: :error,
            line_number: index + 1,
            migration_name: migration_name,
            title: "Concurrent Index Without disable_ddl_transaction!",
            description: "Creating an index with algorithm: :concurrently must be run outside of a transaction (disable_ddl_transaction!).",
            message: "algorithm: :concurrently used without disable_ddl_transaction!",
            recommendation: "Call disable_ddl_transaction! at the top of the migration when using concurrent index creation",
            metadata: { operation: "add_index", risk_level: :high }
          }
        ]
      end

      private_class_method def self.detect_table_locking_operations(content, migration_name)
        risks = []
        lines = content.lines

        lines.each_with_index do |line, index|
          next if line.strip.start_with?("#") || line.strip.empty?

          case line
          when /\bremove_column\b/
            risks << {
              type: :remove_column_lock,
              severity: :error,
              line_number: index + 1,
              migration_name: migration_name,
              title: "Remove Column Locks Table",
              description: "Removing a column rewrites the entire table, causing extended lock.",
              message: "remove_column operation locks table",
              recommendation: "Use a safe remove pattern or separate the operation",
              metadata: { operation: "remove_column", risk_level: :high, locking: true }
            }
          when /\bchange_column\b/
            risks << {
              type: :change_column_lock,
              severity: :error,
              line_number: index + 1,
              migration_name: migration_name,
              title: "Change Column Locks Table",
              description: "Changing a column type rewrites the entire table, causing extended lock.",
              message: "change_column operation locks table",
              recommendation: "Create new column, migrate data separately, then remove old column",
              metadata: { operation: "change_column", risk_level: :high, locking: true }
            }
          when /\brename_column\b/
            risks << {
              type: :rename_column_lock,
              severity: :warn,
              line_number: index + 1,
              migration_name: migration_name,
              title: "Rename Column Brief Lock",
              description: "Renaming a column briefly locks the table during metadata update.",
              message: "rename_column operation locks table briefly",
              recommendation: "Use with caution on large tables",
              metadata: { operation: "rename_column", risk_level: :medium, locking: true }
            }
          end
        end

        risks
      end

      private_class_method def self.detect_non_null_additions(content, migration_name)
        risks = []
        lines = content.lines

        lines.each_with_index do |line, index|
          next unless line.include?("add_column")
          next if line.strip.start_with?("#")

          if line.include?("null: false") && !line.include?("default:")
            risks << {
              type: :non_null_no_default,
              severity: :error,
              line_number: index + 1,
              migration_name: migration_name,
              title: "Non-NULL Column Without Default",
              description: "Adding a NOT NULL column without a default value will fail on populated tables.",
              message: "add_column null: false (no default)",
              recommendation: "Provide a default value or add the column nullable and backfill separately",
              metadata: { operation: "add_column", risk_level: :high }
            }
          end
        end

        risks
      end

      private_class_method def self.detect_full_table_updates(content, migration_name)
        risks = []
        lines = content.lines

        lines.each_with_index do |line, index|
          next if line.strip.start_with?("#")

          if line.include?(".update_all") || line.include?(".delete_all")
            risks << {
              type: :full_table_update,
              severity: :error,
              line_number: index + 1,
              migration_name: migration_name,
              title: "Full-Table Update in Migration",
              description: "Updating all rows in a migration locks the table and is slow on large tables.",
              message: "update_all or delete_all in migration",
              recommendation: "Move large updates to a separate task and process rows in batches",
              metadata: { operation: "updateall", risk_level: :high, locking: true }
            }
          end
        end

        risks
      end

      private_class_method def self.detect_data_backfill_in_migration(content, migration_name)
        risks = []
        lines = content.lines

        lines.each_with_index do |line, index|
          next if line.strip.start_with?("#") || line.strip.empty?

          # Detect direct model class usage patterns
          if line.match?(/\b[A-Z]\w*\.(find|find_each|find_in_batches|all|where|update|create|delete|update_all|delete_all)\b/)
            # Filter out common non-model constants
            next if line.match?(/\b(Date|Time|DateTime|Hash|Array|String|Integer|Float|Symbol|Regexp)\b/)

            risks << {
              type: :data_backfill_in_migration,
              severity: :error,
              line_number: index + 1,
              migration_name: migration_name,
              title: "Data Backfill Using App Models in Migration",
              description: "Using ActiveRecord models in migrations is risky because models can change independently. Large data operations should be performed outside migrations.",
              message: "ActiveRecord model usage detected: #{line.strip[0..80]}",
              recommendation: "Move data backfill to a separate rake task or post-deploy job; prefer raw SQL batching if necessary",
              metadata: { operation: "data_backfill", risk_level: :high }
            }
          end
        end

        risks
      end

      # Only inspect SQL that is inside execute("...") / execute('...') or heredocs started by execute <<~SQL
      private_class_method def self.detect_unsafe_raw_sql(content, migration_name)
        risks = []
        lines = content.lines

        in_heredoc = false
        heredoc_tag = nil

        lines.each_with_index do |line, index|
          stripped = line.strip
          next if stripped.start_with?("#") || stripped.empty?

          # Detect execute with inline quoted SQL
          if line.match?( /\bexecute\s*\(?\s*("[^"]+"|'[^']+')/ )
            sql_match = line.match(/\bexecute\s*\(?\s*"([^"]+)"|\bexecute\s*\(?\s*'([^']+)'/)
            sql = sql_match && (sql_match[1] || sql_match[2])
            upcase_sql = sql.to_s.upcase

            if upcase_sql.include?("TRUNCATE")
              risks << build_raw_sql_risk(:dangerous_raw_sql, :error, index + 1, migration_name, "TRUNCATE in Migration", "TRUNCATE detected in raw SQL")
            end

            if upcase_sql.include?("DROP")
              risks << build_raw_sql_risk(:dangerous_raw_sql, :error, index + 1, migration_name, "DROP in Migration", "DROP detected in raw SQL")
            end

            if upcase_sql.include?("LOCK TABLE")
              risks << build_raw_sql_risk(:explicit_table_lock, :warn, index + 1, migration_name, "Explicit Table Lock", "LOCK TABLE detected in raw SQL")
            end

            if (upcase_sql.include?("UPDATE") || upcase_sql.include?("DELETE")) && !upcase_sql.include?("WHERE")
              risks << build_raw_sql_risk(:unsafe_raw_sql_full_table, :error, index + 1, migration_name, "Full Table SQL Without WHERE", "Full table operation without WHERE clause")
            end

            next
          end

          # Detect start of heredoc passed to execute
          if stripped.match?(/\bexecute\s*<<[-~]?\s*['"]?SQL['"]?/) || (stripped.start_with?("execute") && line.include?("<<~SQL"))
            in_heredoc = true
            heredoc_tag = "SQL"
            next
          end

          if in_heredoc
            if stripped == heredoc_tag
              in_heredoc = false
              heredoc_tag = nil
              next
            end

            up_sql = line.upcase
            if up_sql.include?("TRUNCATE")
              risks << build_raw_sql_risk(:dangerous_raw_sql, :error, index + 1, migration_name, "TRUNCATE in Migration", "TRUNCATE detected in heredoc SQL")
            end

            if up_sql.include?("DROP")
              risks << build_raw_sql_risk(:dangerous_raw_sql, :error, index + 1, migration_name, "DROP in Migration", "DROP detected in heredoc SQL")
            end

            if (up_sql.include?("UPDATE") || up_sql.include?("DELETE")) && !up_sql.include?("WHERE")
              risks << build_raw_sql_risk(:unsafe_raw_sql_full_table, :error, index + 1, migration_name, "Full Table SQL Without WHERE", "Full table operation without WHERE clause in heredoc")
            end

            next
          end
        end

        risks
      end

      private_class_method def self.build_raw_sql_risk(type, severity, line_number, migration_name, title, message)
        {
          type: type,
          severity: severity,
          line_number: line_number,
          migration_name: migration_name,
          title: title,
          description: "Raw SQL detected in migration file.",
          message: message,
          recommendation: "Avoid raw SQL in migrations or ensure operations are safe and batched.",
          metadata: { operation: "raw_sql" }
        }
      end
    end
  end
end

