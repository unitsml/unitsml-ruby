# frozen_string_literal: true

require "spec_helper"

RSpec.describe Unitsml::MathmlSerializer do
  def representative_cases
    {
      "unitsml(km)" => {},
      "unitsml(degC)" => {},
      "unitsml(kg*m/s^2)" => {},
      "unitsml(m^(1/2))" => {},
      "unitsml(sqrt(m))" => {},
      "unitsml(mm*s^((-2)))" => {},
      "unitsml(1/s)" => {},
      "unitsml(deg)" => { value: "30.2" },
    }
  end

  def slow_mathml(formula, options)
    formula.send(:root_mathml, formula.send(:update_options, options))
  end

  def serialized_math
    mi = Unitsml::MathmlNode.new(:mi, value: "a<b")
    mo = Unitsml::MathmlNode.new(:mo, value: "+")
    math = Unitsml::MathmlNode.new(
      :math,
      { display: "block", mi_value: [mi], mo_value: [mo] },
    )
    math.element_order = %i[mi mo]
    described_class.serialize(math)
  end

  it "matches Mml byte for byte for representative formulas" do
    representative_cases.each do |input, options|
      formula = Unitsml::Parser.new(input).parse
      expect(formula.to_mathml(options))
        .to eq(slow_mathml(formula, options)), input
    end
  end

  it "keeps the fast-node switch off outside Formula rendering" do
    Unitsml.parse("unitsml(km)").to_mathml
    expect(Unitsml::MathmlHelper.fast_nodes?).to be_nil
    unit = Unitsml::Unit.new("m")
    expect(unit.to_mathml({})[:value]).to be_a(Mml::V4::Mi)
  end

  it "resets the fast-node switch after an exception" do
    expect do
      Unitsml::MathmlHelper.with_fast_nodes { raise "boom" }
    end.to raise_error("boom")
    expect(Unitsml::MathmlHelper.fast_nodes?).to be_nil
  end

  it "serializes nodes with attributes, escaping and ordered children" do
    expected = <<~XML.chomp
      <math xmlns="http://www.w3.org/1998/Math/MathML" display="block">
        <mi>a&lt;b</mi>
        <mo>+</mo>
      </math>
    XML
    expect(serialized_math).to eq(expected)
  end

  it "copies content on MathmlNode#with_content without mutating the source" do
    node = Unitsml::MathmlNode.new(
      :mi, attrs: { "mathvariant" => "normal" }, value: "m"
    )
    copy = node.with_content("km")
    expect(copy.value).to eq(["km"])
    expect(copy.attrs).to eq("mathvariant" => "normal")
    expect(node.value).to eq(["m"])
  end
end
