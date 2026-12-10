# frozen_string_literal: true

require "spec_helper"

# The SI Brochure number-unit spacing law (plurimath#644, slice 1): a
# space always separates the numerical value from its unit — the space
# reads as a multiplication sign — except the plane-angle units (degree,
# arcminute, arcsecond), whose symbols attach directly. Degree Celsius
# keeps its space, so the exception is decided by the unit's symbol id,
# never by the leading glyph. The value arrives as the value: input
# option ("unitsml(degC, value: 30.2)") or the to_*(value:) render
# option.
RSpec.describe Unitsml::Formula do
  def formula(input)
    Unitsml::Parser.new(input).parse
  end

  %w[degC m m/s^2].each do |input|
    it "separates #{input} from its value with a space" do
      expect(formula(input).to_latex(value: "30.2"))
        .to match(/\A30\.2 /)
    end
  end

  it "attaches the plane-angle degree directly to its value" do
    latex = formula("deg").to_latex(value: "30")

    expect(latex).to eq("30\\ensuremath{\\mathrm{^{\\circ}}}")
    expect(formula("deg").to_unicode(value: "30")).to eq("30º")
  end

  # degree Celsius is the documented counterexample: its symbol starts
  # with the degree glyph yet keeps the space
  it "keeps degree Celsius's space where a bare degree would drop it" do
    expect(formula("degC").to_unicode(value: "30.2")).to eq("30.2 °C")
    expect(formula("deg").to_unicode(value: "30")).to eq("30º")
  end

  it "carries the value through every writer" do
    formula = formula("degC")

    expect(formula.to_asciimath(value: "30.2")).to eq("30.2 degC")
    expect(formula.to_unicode(value: "30.2")).to eq("30.2 °C")
    expect(formula.to_html(value: "30.2")).to include("30.2&#xa0;")
    expect(formula.to_mathml(value: "30.2"))
      .to match(%r{<mn>30\.2</mn>\s*<mspace width="thickmathspace"/>})
  end

  it "leaves the degree's MathML without the gap" do
    mathml = formula("deg").to_mathml(value: "30")

    expect(mathml).to match(%r{<mn>30</mn>\s*<mi})
    expect(mathml).not_to include("mspace")
  end

  it "renders the unit alone exactly as before when no value is given" do
    plain = "\\ensuremath{\\mathrm{^{\\circ}C}}"

    expect(formula("degC").to_latex).to eq(plain)
    expect(formula("degC").to_latex(value: nil)).to eq(plain)
  end

  it "takes the value from the input's options above the call's" do
    from_input = formula("unitsml(degC, value: 30.2)")

    expect(from_input.to_unicode).to eq("30.2 °C")
    expect(from_input.to_unicode(value: "12"))
      .to eq("12 °C")
  end

  it "refuses a value that is not a String or Numeric" do
    expect { formula("degC").to_unicode(value: %w[30]) }
      .to raise_error(Unitsml::Errors::InvalidUnitEntryError)
  end
end
