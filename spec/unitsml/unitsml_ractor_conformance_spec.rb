# frozen_string_literal: true

require "spec_helper"

RSpec.describe Unitsml do
  def conformance_result
    Ractor.new do
      formula = Unitsml.parse("unitsml(km/s)")
      [formula.norm_text, formula.to_latex, formula.to_xml.include?("<Unit")]
    end
  end

  # A parse under an explicit Context, then rendering after the block.
  def explicit_context_formula_result
    Ractor.new do
      context = Unitsml::Context.new
      formula = Unitsml.parse("unitsml(km)", context: context)
      ambient = Unitsml::Context.current
      latex = formula.to_latex
      [
        formula.context.equal?(context),
        latex,
        formula.to_xml.include?("<Unit"),
        ambient.unitsdb_cache.empty?,
        context.unitsdb_cache.key?(:database),
      ]
    end
  end

  # A quantity built under an explicit Context, converted after the block.
  def explicit_context_quantity_result
    Ractor.new do
      context = Unitsml::Context.new
      quantity = Unitsml::Quantity.new(value: 2, unit_expression: "km",
                                       context: context)
      converted = quantity.convert_to("m")
      [
        converted.value.to_s,
        converted.context.equal?(context),
        Unitsml::Context.current.unitsdb_cache.empty?,
      ]
    end
  end

  def isolated_context_result(position)
    Ractor.new(position) do |index|
      context = Unitsml::Context.new
      Unitsml.parse(index.zero? ? "unitsml(km)" : "unitsml(mi)",
                    context: context).to_xml
      [
        context.unitsdb_cache[:database].object_id,
        Unitsml::Context.with(context) { Unitsml::Configuration.context.id },
      ]
    end
  end

  describe "Ractor conformance" do
    it "parses and renders in a worker Ractor with no setup" do
      skip_unsupported_worker_ractor!
      result = ractor_value(conformance_result)
      expect([result[0], result[1].include?("\\mathrm{m}"), result[2]])
        .to eq(["km/s", true, true])
    end

    it "runs with an explicit Context" do
      context = described_class::Context.new

      formula = described_class.parse("unitsml(m)", context: context)

      expect(formula.norm_text).to eq("m")
      expect(context.unitsdb_cache).not_to be_empty
      expect(described_class::Context.current).not_to be(context)
    end

    it "accepts an explicit Context from compose" do
      context = described_class::Context.new

      formula = described_class.compose(units: ["m"], context: context)

      expect(formula.norm_text).to eq("m")
      expect(context.unitsdb_cache).not_to be_empty
    end

    it "resolves an explicit Context's Formula after the block in a worker" do
      skip_unsupported_worker_ractor!

      expect(ractor_value(explicit_context_formula_result))
        .to eq([true, "k\\ensuremath{\\mathrm{m}}", true, true, true])
    end

    it "resolves an explicit Context's Quantity after the block in a worker" do
      skip_unsupported_worker_ractor!

      expect(ractor_value(explicit_context_quantity_result))
        .to eq(["2000/1", true, true])
    end

    it "gives each worker Ractor's explicit Context its own mutable state" do
      skip_unsupported_worker_ractor!

      results = Array.new(2) do |index|
        ractor_value(isolated_context_result(index))
      end

      expect(results[0][0]).not_to eq(results[1][0])
      expect(results[0][1]).not_to eq(results[1][1])
    end
  end
end
