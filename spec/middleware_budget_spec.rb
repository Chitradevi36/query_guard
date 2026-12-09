# frozen_string_literal: true

require "spec_helper"
require "tmpdir"
require "json"

RSpec.describe QueryGuard::Middleware, "budget enforcement" do
  let(:config) do
    QueryGuard::Config.new.tap do |c|
      c.enabled_environments = %i[development test]
      c.stats_path = File.join(Dir.mktmpdir, "query_guard", "stats.json")
      c.budget.for("posts#index", count: 2)
    end
  end

  def build_app(config, queries:, action: "index")
    inner = lambda do |env|
      stats = Thread.current[:query_guard_stats]
      stats[:count] += queries
      stats[:total_duration_ms] += queries * 1.5
      env["action_dispatch.request.parameters"] = { "controller" => "posts", "action" => action }
      [200, {}, ["ok"]]
    end
    described_class.new(inner, config)
  end

  before { ENV["RACK_ENV"] = "test" }

  it "raises in :raise mode when the budget is exceeded" do
    config.budget.mode = :raise
    expect { build_app(config, queries: 5).call({}) }
      .to raise_error(QueryGuard::Budget::Violation, /posts#index: Query count exceeded \(5 > 2\)/)
  end

  it "calls on_violation in :notify mode" do
    seen = []
    config.budget.mode = :notify
    config.budget.on_violation = ->(key, v) { seen << [key, v[:type]] }
    build_app(config, queries: 5).call({})
    expect(seen).to eq([["posts#index", :budget_exceeded_count]])
  end

  it "does nothing when within budget" do
    config.budget.mode = :raise
    expect { build_app(config, queries: 1).call({}) }.not_to raise_error
  end

  it "ignores actions without a budget" do
    config.budget.mode = :raise
    expect { build_app(config, queries: 50, action: "show").call({}) }.not_to raise_error
  end

  it "writes per-action stats to the stats file" do
    config.budget.mode = :log
    allow(config.budget).to receive(:log_violations)
    build_app(config, queries: 5).call({})

    data = JSON.parse(File.read(config.stats_path))
    entry = data["actions"]["posts#index"]
    expect(data["schema_version"]).to eq(1)
    expect(entry["query_count"]).to eq(5)
    expect(entry["budget"]).to eq("count" => 2)
    expect(entry["violations"]).to eq(["budget_exceeded_count"])
  end

  it "skips the stats file when stats_path is nil" do
    config.stats_path = nil
    config.budget.mode = :log
    expect { build_app(config, queries: 1).call({}) }.not_to raise_error
  end
end
