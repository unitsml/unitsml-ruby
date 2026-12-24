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
      skip_unsupported_worker_ractor!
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

  describe "ownership of domain objects" do
    let(:context) { described_class.new }
    let(:quantity) do
      Unitsml::Quantity.new(value: 2, unit_expression: "km", context: context)
    end

    # A cold ambient Context shows every lookup the owning Context took over.
    def cold_ambient_cache
      described_class.current.reset_unitsdb_cache
      described_class.current
    end

    # Name, LaTeX, prefix name and dimension symbol of leaves built under
    # +own_context+.
    def leaf_renders(own_context)
      unit = Unitsml::Unit.new("m", prefix: "k", context: own_context)
      [
        unit.enumerated_name,
        unit.to_latex,
        Unitsml::Prefix.new("k", context: own_context).name,
        Unitsml::Dimension.new("dim_L", context: own_context).dim_symbols.html,
      ]
    end

    # The database, collection and register two explicit Contexts each end up
    # with when they are used concurrently, one per thread.
    def concurrent_context_states
      # Process-wide model state is warmed first: the assertion is about the
      # two Contexts, not about first-use compilation.
      Unitsml.parse("unitsml(km)").to_xml

      [described_class.new, described_class.new].map do |own_context|
        Thread.new do
          described_class.with(own_context) do
            Unitsml.parse("unitsml(km)").to_xml
            state_of(own_context)
          end
        end
      end.map(&:value)
    end

    def state_of(own_context)
      {
        database: own_context.unitsdb_cache[:database],
        units: own_context.unitsdb_cache[:units],
        register: Unitsml::Configuration.context,
      }
    end

    it "carries the explicit Context on a parsed Formula and its leaves" do
      formula = Unitsml.parse("unitsml(km)", context: context)
      unit = formula.value.first

      expect(formula.context).to equal(context)
      expect(unit.context).to equal(context)
      expect(unit.prefix.context).to equal(context)
    end

    it "carries the current Context when no explicit one is given" do
      ambient = described_class.current

      expect(Unitsml.parse("unitsml(km)").context).to equal(ambient)
      expect(Unitsml::Unit.new("m").context).to equal(ambient)
    end

    it "keeps ownership out of value equality" do
      expect(Unitsml::Unit.new("m", context: context)).to eq(Unitsml::Unit.new("m"))
      expect(Unitsml.parse("unitsml(km)", context: context))
        .to eq(Unitsml.parse("unitsml(km)"))
    end

    it "resolves a parsed Formula against its Context after the block" do
      formula = Unitsml.parse("unitsml(km)", context: context)
      ambient = cold_ambient_cache

      expect(formula.to_xml).to include("<Unit")
      expect(formula.to_latex).to eq("k\\ensuremath{\\mathrm{m}}")

      expect(context.unitsdb_cache).to include(:database, :units, :dimensions)
      expect(ambient.unitsdb_cache).to be_empty
    end

    it "resolves a composed Formula against its Context after the block" do
      formula = Unitsml.compose(units: ["m"], context: context)
      ambient = cold_ambient_cache

      expect(formula.to_xml).to include("<Unit")

      expect(formula.context).to equal(context)
      expect(context.unitsdb_cache).not_to be_empty
      expect(ambient.unitsdb_cache).to be_empty
    end

    it "resolves directly built leaves against their Context" do
      ambient = cold_ambient_cache

      expect(leaf_renders(context))
        .to eq(["metre", "k\\ensuremath{\\mathrm{m}}", "kilo", "&#x1D5AB;"])
      expect(ambient.unitsdb_cache).to be_empty
    end

    it "resolves a Quantity built under a Context against it" do
      ambient = cold_ambient_cache
      converted = quantity.convert_to("m")

      expect(quantity.dimension_id).to eq("NISTd1")
      expect(converted.value).to eq(2000)
      # a derived quantity keeps the Context it was derived in
      expect(converted.context).to equal(context)
      expect(ambient.unitsdb_cache).to be_empty
    end

    it "gives two concurrent explicit Contexts separate mutable state" do
      results = concurrent_context_states

      expect(results[0][:database]).not_to equal(results[1][:database])
      expect(results[0][:units]).not_to equal(results[1][:units])
      expect(results[0][:register]).not_to equal(results[1][:register])
      expect(results[0][:register].id).not_to eq(results[1][:register].id)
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
