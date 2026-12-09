# frozen_string_literal: true
require "active_support/notifications"

module QueryGuard
  module Subscriber
    SQL_EVENT = "sql.active_record"

    def self.install!(config)
      return if @installed

      @subscriber = ActiveSupport::Notifications.subscribe(SQL_EVENT) do |_, started, finished, _, payload|
        context = Thread.current[:query_guard_context]
        next unless context # only track inside our middleware window

        stats = Thread.current[:query_guard_stats]
        next unless stats

        name = payload[:name].to_s
        next if name == "SCHEMA"

        sql = payload[:sql].to_s
        next if config.ignored_sql.any? { |r| r === sql }

        duration_ms = (finished - started) * 1000.0
        
        # Collect query into context (new behavior)
        context.add_query(
          sql: sql,
          duration_ms: duration_ms,
          name: name,
          started_at: Time.at(started),
          finished_at: Time.at(finished)
        )

        # Legacy: Also update Thread.current stats for backward compatibility
        stats = Thread.current[:query_guard_stats] ||= { count: 0, total_duration_ms: 0.0, violations: [] }
        stats[:count] += 1
        stats[:total_duration_ms] += duration_ms

        fp = QueryGuard::Fingerprint.generate(sql)
        stats[:fingerprints][fp] += 1

        if config.max_duration_ms_per_query && duration_ms > config.max_duration_ms_per_query
          stats[:violations] << { type: :slow_query, duration_ms: duration_ms.round(2), sql: sql }
        end

        max = config.max_query_events_per_req || 200
        if stats[:queries].length < max
          stats[:queries] << {
            sql: sql,
            duration_ms: duration_ms.round(2),
            occurred_at: Time.now.utc.iso8601
          }
        end
      end

      @installed = true
    end

    def self.uninstall!
      ActiveSupport::Notifications.unsubscribe(@subscriber) if @subscriber
      @subscriber = nil
      @installed = false
    end
  end
end
