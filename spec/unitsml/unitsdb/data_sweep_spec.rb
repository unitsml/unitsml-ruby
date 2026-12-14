# frozen_string_literal: true

require "spec_helper"

# Data-only sweep over the bundled unitsdb registry — no parser and no
# artifact, so it runs against any data checkout: the incident invariant
# is that a dated realization (unitsdb `status: historic`) never wins a
# symbol from the unit in force, and every short name keeps resolving
# to the record that carries it.
RSpec.describe "unitsdb resolution sweep" do
  def unitsml_id(unit)
    unit.identifiers.find { |identifier| identifier.type == "unitsml" }&.id
  end

  it "resolves no current unit's symbol token to a historic unit" do
    registry = Unitsml::Unitsdb.units
    current = registry.units.reject { |unit| registry.historic?(unit) }
    failures = current.flat_map do |unit|
      unit.symbols.to_a.flat_map { |symbol| [symbol.id, symbol.ascii] }
          .compact.uniq.filter_map do |token|
        found = registry.find_by_symbol_id(token)
        next if found.nil? || !registry.historic?(found)

        "#{token} on #{unitsml_id(unit)} resolves to historic #{unitsml_id(found)}"
      end
    end
    expect(failures).to eq([])
  end

  it "resolves every unit's short name to the record that carries it" do
    registry = Unitsml::Unitsdb.units
    failures = registry.units.filter_map do |unit|
      short = unit.short
      next if short.nil? || short.empty?

      found = registry.units.find { |candidate| candidate.short == short }
      if unitsml_id(found) != unitsml_id(unit)
        "#{short}: expected #{unitsml_id(unit)}, got #{unitsml_id(found)}"
      end
    end
    expect(failures).to eq([])
  end
end
