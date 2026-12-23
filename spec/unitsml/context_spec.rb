# frozen_string_literal: true

require "spec_helper"

RSpec.describe Unitsml::Context do
  describe ".current" do
    it "returns one instance per thread" do
      expect(described_class.current).to equal(described_class.current)
    end

    it "shares the thread's Context across Fibers" do
      described_class.current.conversion_register = :marker

      value = Fiber.new { described_class.current.conversion_register }.resume

      expect(value).to eq(:marker)
    ensure
      described_class.current.conversion_register = nil
    end

    it "gives each thread its own Context" do
      described_class.current.conversion_register = :main

      other = Thread.new { described_class.current.conversion_register }.value

      expect(other).to be_nil
    ensure
      described_class.current.conversion_register = nil
    end

    it "gives each worker Ractor its own Context" do
      skip "Ractor is required" unless defined?(Ractor) &&
        Ractor.respond_to?(:new)
      described_class.current.conversion_register = :main

      expect(ractor_context_markers)
        .to eq([[true, "worker-0"], [true, "worker-1"]])
    ensure
      described_class.current.conversion_register = nil
    end

    it "starts a fresh Context after .reset" do
      before_reset = described_class.current

      described_class.reset

      expect(described_class.current).not_to equal(before_reset)
    end
  end

  describe "context areas" do
    it "memoizes the parser artifact" do
      artifact = described_class.current.artifact

      expect(described_class.current.artifact).to equal(artifact)
    end

    it "memoizes the UnitsDB cache and resets it on demand" do
      context = described_class.current
      cache = context.unitsdb_cache

      expect(context.unitsdb_cache).to equal(cache)
      context.reset_unitsdb_cache
      expect(context.unitsdb_cache).not_to equal(cache)
    end

    it "memoizes the conversion memo and the configuration registry" do
      context = described_class.current
      registry = context.configuration_registry

      expect(context.conversion_memo).to equal(context.conversion_memo)
      expect(context.configuration_registry).to equal(registry)
    end
  end

  def ractor_context_markers
    Array.new(2) do |index|
      Ractor.new(index) do |position|
        context = Unitsml::Context.current
        context.conversion_register = "worker-#{position}"
        [context.equal?(Unitsml::Context.current), context.conversion_register]
      end
    end.map { |ractor| ractor_value(ractor) }
  end
end
