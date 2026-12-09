# frozen_string_literal: true

require "json"
require "fileutils"
require "time"

module QueryGuard
  # Writes the latest per-action query stats to a JSON file
  # (default: tmp/query_guard/stats.json) so external tools such as the
  # QueryGuard VS Code extension can watch it.
  class StatsWriter
    SCHEMA_VERSION = 1

    def initialize(path)
      @path = path
      @mutex = Mutex.new
    end

    # Record the result of one request/job for the given action key
    # (e.g. "posts#index"). `budget` is the rule hash or nil.
    def record(key, stats, budget: nil, violations: [])
      return unless @path

      entry = {
        "query_count" => stats[:count],
        "total_duration_ms" => stats[:total_duration_ms].to_f.round(2),
        "budget" => budget && budget.transform_keys(&:to_s),
        "violations" => violations.map { |v| v[:type].to_s },
        "updated_at" => Time.now.utc.iso8601(3)
      }

      @mutex.synchronize do
        data = read
        data["actions"][key.to_s] = entry
        data["updated_at"] = entry["updated_at"]
        write(data)
      end
    rescue StandardError
      # Never let stats export break a request.
      nil
    end

    private

    def read
      parsed = File.exist?(@path) ? JSON.parse(File.read(@path)) : {}
      parsed["actions"] ||= {}
      parsed["schema_version"] = SCHEMA_VERSION
      parsed
    rescue JSON::ParserError
      { "schema_version" => SCHEMA_VERSION, "actions" => {} }
    end

    def write(data)
      FileUtils.mkdir_p(File.dirname(@path))
      tmp = "#{@path}.#{Process.pid}.tmp"
      File.write(tmp, JSON.pretty_generate(data))
      File.rename(tmp, @path)
    end
  end
end
