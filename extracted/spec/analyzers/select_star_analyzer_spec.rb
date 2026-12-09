# frozen_string_literal: true

require "spec_helper"

RSpec.describe QueryGuard::Analyzers::SelectStarAnalyzer do
  let(:analyzer) { described_class.new }
  let(:config) { QueryGuard::Config.new }

  describe "initialization" do
    it "has name :select_star" do
      expect(analyzer.name).to eq(:select_star)
    end
  end

  describe "#analyze" do
    it "detects SELECT * queries" do
      context = QueryGuard::Core::Context.new
      context.add_query(sql: "SELECT id, name FROM users", duration_ms: 10.0)
      context.add_query(sql: "SELECT * FROM posts", duration_ms: 10.0)
      
      config.block_select_star = true
      findings = analyzer.analyze(context, config)

      expect(findings).to have_length(1)
      expect(findings[0].rule_name).to eq(:select_star_detected)
      expect(findings[0].analyzer_name).to eq(:select_star)
      expect(findings[0].title).to eq("SELECT * Used")
      expect(findings[0].metadata[:sql]).to include("SELECT *")
    end

    it "is case-insensitive" do
      context = QueryGuard::Core::Context.new
      context.add_query(sql: "select * from users", duration_ms: 10.0)
      context.add_query(sql: "SeLeCt * FrOm posts", duration_ms: 10.0)
      
      config.block_select_star = true
      findings = analyzer.analyze(context, config)

      expect(findings).to have_length(2)
    end

    it "returns empty when not configured" do
      context = QueryGuard::Core::Context.new
      context.add_query(sql: "SELECT * FROM users", duration_ms: 10.0)
      
      config.block_select_star = false
      findings = analyzer.analyze(context, config)

      expect(findings).to be_empty
    end

    it "ignores queries matching ignored_sql patterns" do
      context = QueryGuard::Core::Context.new
      context.add_query(sql: "PRAGMA table_info(*)", duration_ms: 10.0)
      context.add_query(sql: "SELECT * FROM users", duration_ms: 10.0)
      
      config.block_select_star = true
      config.ignored_sql = [/^PRAGMA /i]
      findings = analyzer.analyze(context, config)

      expect(findings).to have_length(1)
      expect(findings[0].metadata[:sql]).to eq("SELECT * FROM users")
    end

    it "includes column-specification recommendations" do
      context = QueryGuard::Core::Context.new
      context.add_query(sql: "SELECT * FROM users", duration_ms: 10.0)
      
      config.block_select_star = true
      findings = analyzer.analyze(context, config)

      expect(findings[0].recommendations).to include(
        a_string_matching(/specify/)
      )
    end

    it "respects configured severity" do
      context = QueryGuard::Core::Context.new
      context.add_query(sql: "SELECT * FROM users", duration_ms: 10.0)
      
      config.block_select_star = true
      config.select_star_severity = :error
      findings = analyzer.analyze(context, config)

      expect(findings[0].severity).to eq(:error)
    end
  end
end
