# frozen_string_literal: true

require "spec_helper"

RSpec.describe QueryGuard::Migrations::MigrationRiskDetectors do
  describe "dangerous raw SQL detection" do
    it "detects TRUNCATE inside execute string in a migration" do
      content = <<~'RUBY'
        class TruncateMigration < ActiveRecord::Migration[6.0]
          def change
            execute "TRUNCATE TABLE users"
          end
        end
      RUBY

      risks = described_class.detect_risks(content, "TruncateMigration")
      types = risks.map { |r| r[:type] }
      expect(types).to include(:dangerous_raw_sql)
    end

    it "does not flag safe migrations without raw SQL" do
      content = <<~'RUBY'
        class SafeMigration < ActiveRecord::Migration[6.0]
          def change
            add_column :users, :bio, :text
          end
        end
      RUBY

      risks = described_class.detect_risks(content, "SafeMigration")
      types = risks.map { |r| r[:type] }
      expect(types).not_to include(:dangerous_raw_sql)
    end

    it "does not flag non-migration Ruby files that use String#truncate" do
      content = <<~'RUBY'
        module SomeService
          class Importer
            def process_row(row_hash, line_number)
              @errors << "Row \\#{line_number}: could not parse — \\#{row_hash.inspect.truncate(200)}"
            end
          end
        end
      RUBY

      risks = described_class.detect_risks(content, "SomeService")
      types = risks.map { |r| r[:type] }
      # No raw SQL findings should be present
      expect(types).not_to include(:dangerous_raw_sql, :unsafe_raw_sql_full_table, :explicit_table_lock)
    end
  end
end
