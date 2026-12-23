# frozen_string_literal: true

require "bundler/setup"

require "simplecov"
SimpleCov.start do
  skip "/spec/"
  enable_coverage :line
  # Ruby 4.0 measures 96%; Ruby 3.4 reports ~79% on the same suite. Keep a
  # floor below the lowest supported Ruby while still catching regressions.
  minimum_coverage 75
end

require_relative "../lib/unitsml"
require "canon"

Dir[File.join(__dir__, "support", "**", "*.rb")].each { |f| require f }

Lutaml::Model::Config.configure do |config|
  config.xml_adapter_type = :moxml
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
