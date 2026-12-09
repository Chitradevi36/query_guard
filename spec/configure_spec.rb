# frozen_string_literal: true

require "spec_helper"

RSpec.describe "QueryGuard.configure" do
  it "yields the config and supports the README quick start" do
    QueryGuard.configure do |config|
      config.budget.mode = :log
      config.budget.for("posts#index", count: 10, duration_ms: 200)
      config.budget.for_job("EmailJob", count: 50)
    end

    expect(QueryGuard.config.budget.budget_for("posts#index")).to eq(count: 10, duration_ms: 200)
  end

  it "defines the logging options used by the middleware and subscriber" do
    expect(QueryGuard::Config.new.log_prefix).to eq("[QueryGuard]")
    expect(QueryGuard::Config.new.max_query_events_per_req).to eq(200)
  end
end
