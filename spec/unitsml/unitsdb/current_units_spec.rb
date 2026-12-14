# frozen_string_literal: true

require "spec_helper"

RSpec.describe Unitsml::Unitsdb::Units do
  # UnitsDB v2.2.4: a dated realization of a unit carries the symbol of the
  # unit it realized (u:meter_1983 is `m`) and is marked `status: historic`.
  # Resolution must give the symbol to the unit in force; the realizations
  # stay reachable under their own short names.
  def unitsml_id(unit)
    unit&.identifiers&.find { |identifier| identifier.type == "unitsml" }&.id
  end

  it "resolves a base-unit symbol to the unit in force" do
    expect(unitsml_id(Unitsml::Unitsdb.units.find_by_symbol_id("m"))).to eq("u:meter")
    expect(unitsml_id(Unitsml::Unitsdb.units.find_by_symbol_id("K"))).to eq("u:kelvin")
    expect(unitsml_id(Unitsml::Unitsdb.units.find_by_symbol_id("degK"))).to eq("u:kelvin")
    expect(unitsml_id(Unitsml::Unitsdb.units.find_by_name("m"))).to eq("u:meter")
  end

  it "keeps a historic realization reachable under its own short name" do
    %w[meter_1889 kelvin_1967].each do |short|
      record = Unitsml::Unitsdb.units.units.find { |candidate| candidate.short == short }
      expect(record.status).to eq("historic")
    end
  end

  it "resolves the same way through the parser" do
    %w[m K].zip(["u:meter", "u:kelvin"]).each do |expression, expected|
      formula = Unitsml.parse("unitsml(#{expression})")
      unit = formula.extract_units(formula.value).first
      expect(unitsml_id(unit.unit_instance)).to eq(expected)
    end
  end
end
