# frozen_string_literal: true

require "spec_helper"

RSpec.describe Unitsml::Logarithmic do
  describe "conversion through the logarithmic_conversion data" do
    it "converts a power level to its reference unit (30 dBm = 1 W)" do
      converted = Unitsml::Quantity.new(value: 30, unit_expression: "dBm")
        .convert_to("W")

      expect(converted.value).to eq(1)
      expect(converted.formula.norm_text).to eq("W")
    end

    it "converts the reference unit back to the level (1 W = 30 dBm)" do
      expect(Unitsml::Quantity.new(value: 1, unit_expression: "W")
        .convert_to("dBm").value).to eq(30)
    end

    it "converts through the reference unit's multiples (1000 mW = 30 dBm)" do
      expect(Unitsml::Quantity.new(value: 1000, unit_expression: "mW")
        .convert_to("dBm").value).to eq(30)
      expect(Unitsml::Quantity.new(value: 30, unit_expression: "dBm")
        .convert_to("mW").value).to eq(1000)
    end

    it "converts a dimensionless ratio level (10 dB = 10)" do
      expect(Unitsml::Quantity.new(value: 10, unit_expression: "dB")
        .convert_to("m/m").value).to eq(10)
      expect(Unitsml::Quantity.new(value: 10, unit_expression: "m/m")
        .convert_to("dB").value).to eq(10)
    end

    it "keeps the relation between the bel and the decibel (10 dB = 1 bel)" do
      expect(Unitsml::Quantity.new(value: 10, unit_expression: "dB")
        .convert_to("bel").value).to eq(1)
      expect(Unitsml::Quantity.new(value: 1, unit_expression: "bel")
        .convert_to("m/m").value).to eq(10)
    end

    it "converts the neper exactly only when the power is 1" do
      expect(Unitsml::Quantity.new(value: 0, unit_expression: "Np")
        .convert_to("m/m").value).to eq(1)
    end

    it "refuses an inexact e-power (1 Np is e, not rational)" do
      expect do
        Unitsml::Quantity.new(value: 1, unit_expression: "Np")
          .convert_to("m/m")
      end
        .to raise_error(Unitsml::Errors::InexactPowerError,
                        /e raised to 1/)
    end

    it "refuses an inexact power (3 dBm is not rational in W)" do
      expect do
        Unitsml::Quantity.new(value: 3, unit_expression: "dBm")
          .convert_to("W")
      end
        .to raise_error(Unitsml::Errors::InexactPowerError,
                        /10 raised to 3\/10/)
    end

    it "refuses an inexact logarithm (2 W is not a whole number of dBm)" do
      expect do
        Unitsml::Quantity.new(value: 2, unit_expression: "W")
          .convert_to("dBm")
      end
        .to raise_error(Unitsml::Errors::InexactPowerError,
                        /base-10 logarithm/)
    end

    it "refuses a level and a linear unit of another dimension" do
      expect do
        Unitsml::Quantity.new(value: 30, unit_expression: "dBm")
          .convert_to("dB")
      end
        .to raise_error(Unitsml::Errors::DimensionMismatchError)
    end

    it "reports the reference dimension of a level unit" do
      expect(Unitsml::Quantity.new(value: 30, unit_expression: "dBm")
        .dimension_vector)
        .to eq(Unitsml::Quantity.new(value: 1, unit_expression: "W")
          .dimension_vector)
    end
  end
end
