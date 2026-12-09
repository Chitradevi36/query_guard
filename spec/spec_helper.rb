# frozen_string_literal: true

require "simplecov"
require "simplecov_json_formatter" if Gem.loaded_specs.key?("simplecov_json_formatter")
SimpleCov.start do
  add_filter "/spec/"
  add_filter "/extracted/"
  formatter SimpleCov::Formatter::MultiFormatter.new([SimpleCov::Formatter::HTMLFormatter, SimpleCov::Formatter::JSONFormatter])
end

require "query_guard"
require "active_support/core_ext/object/blank"

# Many specs assert collection sizes with `have_length(n)`.
RSpec::Matchers.define :have_length do |expected|
  match { |actual| actual.respond_to?(:length) && actual.length == expected }
  failure_message { |actual| "expected length #{expected}, got #{actual.respond_to?(:length) ? actual.length : actual.inspect}" }
end

RSpec.configure do |config|
  # Enable flags like --only-failures and --next-failure
  config.example_status_persistence_file_path = ".rspec_status"

  # Disable RSpec exposing methods globally on `Module` and `main`
  config.disable_monkey_patching!

  config.expect_with :rspec do |c|
    c.syntax = :expect
  end
end
