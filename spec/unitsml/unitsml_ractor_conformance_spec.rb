# frozen_string_literal: true

require "spec_helper"

RSpec.describe Unitsml do
  def conformance_result
    Ractor.new do
      formula = Unitsml.parse("unitsml(km/s)")
      [formula.norm_text, formula.to_latex, formula.to_xml.include?("<Unit")]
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
  end
end
