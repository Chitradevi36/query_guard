# frozen_string_literal: true

source "https://rubygems.org"

# Specify your gem's dependencies in query_guard.gemspec
gemspec

gem "rails", ENV["RAILS_VERSION"] if ENV["RAILS_VERSION"]

gem "rspec", "~> 3.0"

group :test do
  gem "simplecov", require: false
end

# Only needed to run examples/demo/demo.rb. Install with: BUNDLE_WITH=demo bundle install
group :demo, optional: true do
  gem "sqlite3"
end
