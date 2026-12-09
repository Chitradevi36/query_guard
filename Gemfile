# frozen_string_literal: true

source "https://rubygems.org"

# Specify your gem's dependencies in query_guard.gemspec
gemspec

gem "rake", "~> 13.0"
gem "rails", ENV["RAILS_VERSION"] if ENV["RAILS_VERSION"]
gem "sqlite3", require: false

gem "rspec", "~> 3.0"

group :test do
  gem "simplecov", require: false
end
