# frozen_string_literal: true
require "active_support"
require "active_support/notifications"
require "query_guard/version"
require "query_guard/core/query"
require "query_guard/core/finding"
require "query_guard/core/finding_builders"
require "query_guard/core/context"
require "query_guard/analysis/risk_level"
require "query_guard/analysis/risk_detectors"
require "query_guard/analysis/query_risk_classifier"
require "query_guard/explain/adapter_interface"
require "query_guard/explain/postgresql_adapter"
require "query_guard/explain/plan_signals"
require "query_guard/suggest/pattern_extractors"
require "query_guard/suggest/index_suggester"
require "query_guard/explain/explain_enricher"
require "query_guard/analyzers/base"
require "query_guard/analyzers/registry"
require "query_guard/analyzers/slow_query_analyzer"
require "query_guard/analyzers/query_count_analyzer"
require "query_guard/analyzers/query_risk_analyzer"
require "query_guard/budget"
require "query_guard/stats_writer"
require "query_guard/fingerprint"
require "query_guard/trace"
require "query_guard/config"
require "query_guard/subscriber"
require "query_guard/middleware"

module QueryGuard
  class << self
    def config
      @config ||= Config.new
    end

    def configure
      yield(config)
      self
    end

    def install!(app = nil)
      config
      Subscriber.install!(config)

      if defined?(Rails) && Rails.respond_to?(:application) && Rails.application
        Rails.application.config.middleware.use(QueryGuard::Middleware, config)
      elsif app
        app.use(QueryGuard::Middleware, config)
      end

      self
    end

    # Trace a block of code and capture query stats.
    # Returns [result, report] tuple.
    def trace(label, context: {}, &block)
      Trace.trace(label, context: context, &block)
    end
  end
end

if defined?(Rails::Railtie)
  module QueryGuard
    class Railtie < Rails::Railtie
      initializer "query_guard.install" do |app|
        QueryGuard.install!(app)
      end
    end
  end
end
