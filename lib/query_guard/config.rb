# frozen_string_literal: true
require "query_guard/analyzers/base"
require "query_guard/analyzers/registry"
require "query_guard/analyzers/slow_query_analyzer"
require "query_guard/analyzers/query_count_analyzer"
require "query_guard/analyzers/query_risk_analyzer"
require_relative "budget"

module QueryGuard
  class Config
    attr_accessor :enabled_environments

    # Analyzer control
    attr_accessor :disabled_analyzers

    # Severity levels for analyzers
    attr_accessor :slow_query_severity, :query_count_severity

    # Query monitoring thresholds
    attr_accessor :max_queries_per_request, :max_duration_ms_per_query,
                  :raise_on_violation,
                  :analyze_query_risks,  # Enable/disable query risk analysis
                  :use_explain_plans,    # Use EXPLAIN plans for query analysis
                  :explain_enricher,     # Custom EXPLAIN enricher
                  :ignored_sql           # SQL patterns to ignore in analysis

    # Logging / per-request capture
    attr_accessor :log_prefix, :max_query_events_per_req

    attr_reader :analyzer_registry

    # Budget system
    attr_reader :budget

    # Where per-action stats are written for editor tooling (nil disables).
    attr_writer :stats_path

    def stats_path
      return @stats_path if defined?(@stats_path)

      if defined?(Rails) && Rails.respond_to?(:root) && Rails.root
        Rails.root.join("tmp", "query_guard", "stats.json").to_s
      end
    end

    def initialize
      @enabled_environments      = %i[development test]

      # Query monitoring thresholds
      @max_queries_per_request   = 100
      @max_duration_ms_per_query = 100.0
      @raise_on_violation        = false
      @ignored_sql               = [/^PRAGMA /i, /^BEGIN/i, /^COMMIT/i]
      @log_prefix                = "[QueryGuard]"
      @max_query_events_per_req  = 200

      # Analyzer registry and control
      @disabled_analyzers        = []
      @analyzer_registry         = Analyzers::Registry.new
      @analyze_query_risks       = true
      @use_explain_plans         = false
      @explain_enricher          = nil

      # Analyzer severity levels
      @slow_query_severity       = :warn
      @query_count_severity      = :warn

      # Budget system
      @budget = Budget.new

      # Register default analyzers
      @analyzer_registry.register(:slow_query, Analyzers::SlowQueryAnalyzer.new)
      @analyzer_registry.register(:query_count, Analyzers::QueryCountAnalyzer.new)
      @analyzer_registry.register(:query_risk, Analyzers::QueryRiskAnalyzer.new)
    end

    def enabled?(env)
      @enabled_environments.map(&:to_sym).include?(env.to_sym)
    end

    # Disable a specific analyzer by name
    def disable_analyzer(name)
      analyzer_sym = name.to_sym
      @disabled_analyzers << analyzer_sym unless @disabled_analyzers.include?(analyzer_sym)
    end

    # Enable a previously disabled analyzer
    def enable_analyzer(name)
      @disabled_analyzers.delete(name.to_sym)
    end

    # Register a custom analyzer
    def register_analyzer(name, analyzer)
      @analyzer_registry.register(name, analyzer)
    end
  end
end
