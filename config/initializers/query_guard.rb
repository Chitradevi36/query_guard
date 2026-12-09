# frozen_string_literal: true

# Copy this file to config/initializers/query_guard.rb in your Rails app.
QueryGuard.configure do |config|
  config.enabled_environments = %i[development test]

  # :log (default), :notify or :raise
  config.budget.mode = :log

  # Budgets per controller#action and per background job
  config.budget.for("posts#index", count: 10, duration_ms: 200)
  config.budget.for("posts#show", count: 5)
  config.budget.for_job("EmailJob", count: 50)
end
