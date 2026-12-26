# frozen_string_literal: true

require "spec_helper"

RSpec.describe "node render methods with default options" do # rubocop:disable RSpec/DescribeClass
  it "renders a Unit without arguments" do
    unit = Unitsml::Unit.new("m")

    expect(unit.to_mathml[:method_name]).to eq(:mi)
    expect([unit.to_latex, unit.to_asciimath, unit.to_html, unit.to_unicode])
      .to eq(["\\ensuremath{\\mathrm{m}}", "m", "m", "m"])
  end

  it "renders a Dimension without arguments" do
    dimension = Unitsml::Dimension.new("dim_L")

    expect(dimension.to_mathml[:method_name]).to eq(:mi)
    expect([dimension.to_latex, dimension.to_asciimath,
            dimension.to_html, dimension.to_unicode])
      .to eq(["\\ensuremath{\\mathsf{L}}", "L", "&#x1D5AB;", "𝖫"])
  end

  it "renders a Prefix without arguments" do
    prefix = Unitsml::Prefix.new("k")

    expect(prefix.to_mathml).to eq("k")
    expect([prefix.to_latex, prefix.to_asciimath, prefix.to_html,
            prefix.to_unicode]).to eq(%w[k k k k])
  end

  it "renders an instance Prefix without arguments" do
    prefix = Unitsml::Prefix.new("k", true)

    expect(prefix.to_mathml[:method_name]).to eq(:mi)
  end

  it "renders a Number without arguments" do
    number = Unitsml::Number.new("-2")

    expect(number.to_mathml[:method_name]).to eq(:mrow)
    expect([number.to_latex, number.to_asciimath, number.to_html,
            number.to_unicode]).to eq(["-2", "-2", "&#x2212;2", "-2"])
  end

  it "renders an Extender without arguments" do
    extender = Unitsml::Extender.new("*")

    expect(extender.to_mathml[:method_name]).to eq(:mo)
    expect([extender.to_latex, extender.to_asciimath, extender.to_html,
            extender.to_unicode]).to eq(["\\cdot ", "*", "&#x22c5;", "·"])
  end

  it "renders a Sqrt without arguments" do
    sqrt = Unitsml::Sqrt.new(Unitsml::Unit.new("m"))

    expect(sqrt.to_mathml[:method_name]).to eq(:mi)
    expect([sqrt.to_latex, sqrt.to_asciimath, sqrt.to_html, sqrt.to_unicode])
      .to eq(["\\ensuremath{\\mathrm{m}}", "m", "m", "m"])
  end

  it "renders a Fenced node without arguments" do
    fenced = Unitsml::Fenced.new("(", Unitsml::Unit.new("m"), ")")

    expect(fenced.to_mathml[:method_name]).to eq(:mi)
    expect([fenced.to_latex, fenced.to_asciimath, fenced.to_html,
            fenced.to_unicode])
      .to eq(["\\ensuremath{\\mathrm{m}}", "m", "m", "m"])
  end
end
