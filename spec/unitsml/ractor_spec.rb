# frozen_string_literal: true

require "spec_helper"

RSpec.describe "UnitsML Ractor compatibility" do
  before do
    skip "Ractor is required" unless defined?(Ractor) && Ractor.respond_to?(:new)
  end

  def ractor_value(ractor)
    ractor.respond_to?(:value) ? ractor.value : ractor.take
  end

  it "parses and renders units in worker Ractors" do
    inputs = [
      "unitsml(km)",
      "unitsml(degC)",
      "unitsml(kg*m/s^2)",
      "unitsml(degK)",
    ]
    expected = inputs.to_h do |input|
      formula = Unitsml.parse(input)
      [input, [formula.to_latex, formula.to_mathml, formula.to_xml,
               formula.to_html, formula.to_asciimath, formula.to_unicode]]
    end

    results = inputs.map do |input|
      Ractor.new(input) do |text|
        formula = Unitsml.parse(text)
        [formula.to_latex, formula.to_mathml, formula.to_xml,
         formula.to_html, formula.to_asciimath, formula.to_unicode]
      end
    end.map { |ractor| ractor_value(ractor) }

    expect(results).to eq(expected.values)
  end

  it "converts quantities exactly in worker Ractors" do
    results = 4.times.map do |index|
      Ractor.new(index) do |position|
        quantity = Unitsml::Quantity.new(
          value: position + 1,
          unit_expression: "km",
        )
        converted = quantity.convert_to("m")
        [converted.value.to_s, converted.formula.norm_text]
      end
    end.map { |ractor| ractor_value(ractor) }

    expect(results).to eq([
      ["1000/1", "m"],
      ["2000/1", "m"],
      ["3000/1", "m"],
      ["4000/1", "m"],
    ])
  end

  it "localizes in worker Ractors without sharing mutable caches" do
    results = 2.times.map do |index|
      Ractor.new(index) do |position|
        formula = Unitsml.parse("unitsml(cm)")
        Unitsml::Localization.format(
          formula,
          number: (position + 2).to_s,
          plural_category: :other,
          locale: "en",
          width: :long,
        )
      end
    end.map { |ractor| ractor_value(ractor) }

    expect(results).to eq(["2 centimeters", "3 centimeters"])
  end

  it "keeps conversion memoization and cache resets local to each Ractor" do
    results = 2.times.map do |index|
      Ractor.new(index) do |position|
        quantity = Unitsml::Quantity.new(value: 1, unit_expression: "mi")
        first = quantity.convert_to("m").value.to_s
        Unitsml::Unitsdb.reset_caches
        second = quantity.convert_to("m").value.to_s
        [position, first, second]
      end
    end.map { |ractor| ractor_value(ractor) }

    expect(results).to eq([
      [0, "201168/125", "201168/125"],
      [1, "201168/125", "201168/125"],
    ])
  end
end
