# frozen_string_literal: true

require "bundler/setup"

# Coverage is opt-in (COVERAGE=1): SimpleCov 1.3.3 segfaults at exit after
# Ractor tests on Ruby 3.4 and slows the Ractor-heavy suite considerably on
# macOS runners.
if ENV.key?("COVERAGE")
  require "simplecov"
  SimpleCov.start do
    skip "/spec/"
    enable_coverage :line
    minimum_coverage 90
  end
end

require_relative "../lib/unitsml"
require "canon"

Dir[File.join(__dir__, "support", "**", "*.rb")].each { |f| require f }

Lutaml::Model::Config.configure do |config|
  config.xml_adapter_type = :moxml
end

# Worker Ractor examples must not depend on which examples ran before them:
# the warmup publishes the global read-only model state a worker reads, which
# is what lets a worker render instead of compiling that state itself. The
# cold contract — a process that warmed and did nothing else in its main
# Ractor — is covered in a fresh process by
# spec/unitsml/unitsml_ractor_cold_worker_spec.rb.
Unitsml.warm_for_ractors!

RSpec.configure do |config|
  # Enable flags like --only-failures and --next-failure
  config.example_status_persistence_file_path = ".rspec_status"

  # Disable RSpec exposing methods globally on `Module` and `main`
  config.disable_monkey_patching!

  config.expect_with :rspec do |c|
    c.syntax = :expect
  end
end
