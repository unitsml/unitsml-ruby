# frozen_string_literal: true

require "bundler/setup"

require "simplecov"
SimpleCov.start do
  skip "/spec/"
  enable_coverage :line
  # 96.29% measured on the full suite (Ruby 4.0.7); keep a margin for other
  # Ruby versions while preventing untested code from slipping in.
  minimum_coverage 90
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
