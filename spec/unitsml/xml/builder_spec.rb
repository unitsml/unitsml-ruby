# frozen_string_literal: true

require "spec_helper"

RSpec.describe Unitsml::Xml::Builder do
  def unit_input
    {
      dimension_url: "#D_LMT-2",
      id: "U_kg.m.s-2",
      systems: [{ name: "SI", type: "SI_derived" }],
      name: "kg*m*s^-2",
      symbols: [["HTML", "kg&#x22c5;m"],
                ["MathMl", "<math><mi>m</mi></math>"]],
      root_units: [
        { unit: "gram", prefix: "k" },
        { unit: "second", power_numerator: "-2" },
      ],
    }
  end

  def expected_unit
    <<~XML.chomp
      <Unit xmlns="https://schema.unitsml.org/unitsml/1.0" dimensionURL="#D_LMT-2" xml:id="U_kg.m.s-2">
        <UnitSystem name="SI" type="SI_derived" xml:lang="en"/>
        <UnitName xml:lang="en">kg*m*s^-2</UnitName>
        <UnitSymbol type="HTML">kg&amp;#x22c5;m</UnitSymbol>
        <UnitSymbol type="MathMl">&lt;math&gt;&lt;mi&gt;m&lt;/mi&gt;&lt;/math&gt;</UnitSymbol>
        <RootUnits>
          <EnumeratedRootUnit unit="gram" prefix="k"/>
          <EnumeratedRootUnit unit="second" powerNumerator="-2"/>
        </RootUnits>
      </Unit>
    XML
  end

  def expected_prefix
    <<~XML.chomp
      <Prefix xmlns="https://schema.unitsml.org/unitsml/1.0" prefixBase="10" prefixPower="3" xml:id="NISTp10_3">
        <PrefixName xml:lang="en">kilo</PrefixName>
        <PrefixSymbol type="ASCII">k</PrefixSymbol>
        <PrefixSymbol type="LaTeX">k</PrefixSymbol>
      </Prefix>
    XML
  end

  def dimension_components
    [
      { dimension: "Time", symbol: "T", power: "-2" },
      { dimension: "Length", symbol: "L", power: "1" },
    ]
  end

  def expected_dimension
    <<~XML.chomp
      <Dimension xmlns="https://schema.unitsml.org/unitsml/1.0" xml:id="D_LMT-2">
        <Length symbol="L" powerNumerator="1"/>
        <Time symbol="T" powerNumerator="-2"/>
      </Dimension>
    XML
  end

  def expected_empty_quantity
    <<~XML.chomp
      <Quantity xmlns="https://schema.unitsml.org/unitsml/1.0" xml:id="NISTq1" quantityType="base" dimensionURL="#D_L"/>
    XML
  end

  def expected_quantity
    <<~XML.chomp
      <Quantity xmlns="https://schema.unitsml.org/unitsml/1.0" xml:id="q&quot;&lt;&amp;&gt;" quantityType="base" dimensionURL="#D_L">
        <QuantityName xml:lang="en">a&lt;b&amp;c</QuantityName>
      </Quantity>
    XML
  end

  it "emits a Unit with systems, names, symbols and root units" do
    expect(described_class.unit(**unit_input)).to eq(expected_unit)
  end

  it "emits a Prefix with its name and symbol rows" do
    xml = described_class.prefix(
      base: "10", power: "3", id: "NISTp10_3", name: "kilo",
      symbols: [["ASCII", "k"], ["LaTeX", "k"]]
    )
    expect(xml).to eq(expected_prefix)
  end

  it "orders Dimension components" do
    xml = described_class.dimension(
      id: "D_LMT-2", components: dimension_components,
    )
    expect(xml).to eq(expected_dimension)
  end

  it "keeps the last duplicate Dimension component" do
    components = [
      { dimension: "Length", symbol: "L", power: "2" },
      { dimension: "Length", symbol: "L", power: "1" },
    ]
    xml = described_class.dimension(id: "D_L", components: components)
    expect(xml.scan("<Length").size).to eq(1)
    expect(xml).to include('<Length symbol="L" powerNumerator="1"/>')
  end

  it "self-closes an empty Dimension" do
    expect(described_class.dimension(id: "D_L", components: []))
      .to eq('<Dimension xmlns="https://schema.unitsml.org/unitsml/1.0" ' \
             'xml:id="D_L"/>')
  end

  it "escapes text and attribute values" do
    xml = described_class.quantity(
      id: 'q"<&>', quantity_type: nil, dimension_url: "#D_L",
      names: ["a<b&c"]
    )
    expect(xml).to eq(expected_quantity)
  end

  it "self-closes a Quantity without names" do
    xml = described_class.quantity(
      id: "NISTq1", quantity_type: "base", dimension_url: "#D_L",
      names: nil
    )
    expect(xml).to eq(expected_empty_quantity)
  end

  it "self-closes empty Unit children" do
    xml = described_class.unit(
      dimension_url: nil, id: "U_x", systems: [], name: nil,
      symbols: [["HTML", nil]]
    )
    expect(xml).to include('<UnitName xml:lang="en"/>',
                           '<UnitSymbol type="HTML"/>')
  end
end
