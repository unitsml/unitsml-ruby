# frozen_string_literal: true

require "spec_helper"

# SI Brochure (9th ed.) 5.4.1 — quantity calculus (plurimath#644, slice 5):
# "p = 48 kPa may equally be written as p/kPa = 48. It is common practice to
# write the quotient of a quantity and a unit in this way for a column
# heading in a table, so that the entries in the table are simply numbers"
# (and the axes of a graph may be labelled the same way). The quantity
# symbol is a quantity symbol (italic), the unit upright; a compound unit in
# the heading's denominator takes brackets, as in v^2/(m/s^2).
RSpec.describe "SI Brochure quantity calculus" do
  def formula(input)
    Unitsml.parse("unitsml(#{input})")
  end

  describe "the quantity-calculus equation Q = {Q}[Q]" do
    it "writes the quantity symbol, the value and the unit" do
      formula = formula("degC, quantity_symbol: t, value: 30.2")

      expect(formula.to_unicode).to eq("t = 30.2 °C")
      expect(formula.to_asciimath).to eq("t = 30.2 degC")
      expect(formula.to_latex)
        .to eq('t = 30.2 \\ensuremath{\\mathrm{^{\\circ}C}}')
      expect(formula.to_html).to eq("<i>t</i> = 30.2&#xa0;&#176;C")
    end

    it "keeps the plane-angle exception in the value-unit part" do
      formula = formula("deg, quantity_symbol: φ, value: 30")

      expect(formula.to_unicode).to eq("φ = 30º")
    end

    it "carries the equation into MathML" do
      mathml = formula("kPa, quantity_symbol: p, value: 48").to_mathml

      expect(mathml).to match(
        %r{<mi>p</mi>\s*<mo>=</mo>\s*<mn>48</mn>\s*<mspace width="thickmathspace"/>},
      )
      expect(mathml).to include(">kPa</mi>")
    end
  end

  describe "the ratio heading Q/unit" do
    it "writes the quantity symbol over a single unit" do
      formula = formula("nm, quantity_symbol: λ")

      expect(formula.to_unicode).to eq("λ/nm")
      expect(formula.to_asciimath).to eq("λ/nm")
      expect(formula.to_latex).to eq('λ/n\\ensuremath{\\mathrm{m}}')
      expect(formula.to_html).to eq("<i>λ</i>/nm")
      expect(formula.to_mathml).to match(
        %r{<mi>λ</mi>\s*<mo>/</mo>\s*<mi mathvariant="normal">nm</mi>},
      )
    end

    it "keeps a single powered unit unbracketed" do
      expect(formula("m^2, quantity_symbol: A").to_unicode).to eq("A/m^2")
    end

    it "brackets a compound unit in the denominator" do
      formula = formula("m/s^2, quantity_symbol: v")

      expect(formula.to_unicode).to eq("v/(m/s^-2)")
      expect(formula.to_html).to eq(
        "<i>v</i>/(m&#x22c5;s<sup>&#x2212;2</sup>)",
      )
      expect(formula.to_latex).to eq(
        'v/(\\ensuremath{\\mathrm{m}}\\cdot \\ensuremath{\\mathrm{s}}^-2)',
      )
      expect(formula.to_mathml).to match(
        %r{<mi>v</mi>\s*<mo>/</mo>\s*<mo>\(</mo>.*<mo>\)</mo>\s*</math>}m,
      )
    end

    it "takes the quantity symbol from the render option" do
      expect(formula("kPa").to_unicode(quantity_symbol: "p")).to eq("p/kPa")
    end
  end

  describe "invalid quantity symbols" do
    it "refuses an empty or non-string symbol" do
      expect { formula("nm").to_unicode(quantity_symbol: "") }
        .to raise_error(Unitsml::Errors::InvalidUnitEntryError)
      expect { formula("nm").to_unicode(quantity_symbol: 5) }
        .to raise_error(Unitsml::Errors::InvalidUnitEntryError)
    end
  end
end
