# frozen_string_literal: true

require "spec_helper"

# SI Brochure (9th ed.) 5.4.5 and 5.4.6 — composition signs (plurimath#644,
# slice 4): multiplying the values of quantities uses the multiplication sign
# × or brackets, never the half-high dot; a value in scientific notation is
# written as a mantissa (with the concise uncertainty in parentheses where
# one is quoted) times a power of ten, and the concise uncertainty folds out
# to the standard uncertainty value (u(m_n) = 0.000 000 021 × 10^-27 kg from
# m_n = 1.674 927 471 21(21) × 10^-27 kg).
RSpec.describe "SI Brochure composition signs" do
  def formula(input)
    Unitsml.parse("unitsml(#{input})")
  end

  describe "scientific-notation values" do
    it "renders the mantissa times a power of ten in every writer" do
      value = formula("m, value: 0.000000021e-27")

      expect(value.to_unicode).to eq("0.000000021 × 10^-27 m")
      expect(value.to_asciimath).to eq("0.000000021 × 10^-27 m")
      expect(value.to_latex)
        .to eq('0.000000021 \\times 10^{-27} \\ensuremath{\\mathrm{m}}')
      expect(value.to_html)
        .to eq("0.000000021 &#xd7; 10<sup>&#x2212;27</sup>&#xa0;m")
    end

    it "builds the power of ten as MathML elements" do
      mathml = formula("m, value: 0.000000021e-27").to_mathml

      expect(mathml).to match(
        %r{<mn>0\.000000021</mn>\s*<mo>&#xd7;</mo>\s*<msup>\s*<mn>10</mn>},
      )
      expect(mathml).to match(
        %r{<mrow>\s*<mo>&#x2212;</mo>\s*<mn>27</mn>\s*</mrow>},
      )
      expect(mathml).to include('width="thickmathspace"')
    end

    it "writes a positive exponent without a sign" do
      expect(formula("m, value: 1.5e2").to_unicode).to eq("1.5 × 10^2 m")
      expect(formula("m, value: 1.5e2").to_latex)
        .to eq('1.5 \\times 10^{2} \\ensuremath{\\mathrm{m}}')
      expect(formula("m, value: 1.5e2").to_mathml)
        .to match(%r{<msup>\s*<mn>10</mn>\s*<mn>2</mn>\s*</msup>})
    end

    it "takes the structured value from a Hash" do
      value = { mantissa: "1.5", exponent: 2 }

      expect(formula("m").to_unicode(value: value)).to eq("1.5 × 10^2 m")
    end
  end

  describe "the concise uncertainty" do
    it "writes the uncertainty digits in parentheses after the mantissa" do
      value = formula("kg, value: 1.674927471(21)e-27")

      expect(value.to_unicode).to eq("1.674927471(21) × 10^-27 kg")
      expect(value.to_latex).to eq(
        '1.674927471(21) \\times 10^{-27} k\\ensuremath{\\mathrm{g}}',
      )
      expect(value.to_html).to eq(
        "1.674927471(21) &#xd7; 10<sup>&#x2212;27</sup>&#xa0;kg",
      )
      expect(value.to_mathml)
        .to match(%r{<mo>\(</mo>\s*<mn>21</mn>\s*<mo>\)</mo>})
    end

    it "folds the concise digits out to the standard uncertainty value" do
      folded = Unitsml::QuantityValue.coerce("1.674927471(21)e-27")
        .uncertainty_value

      expect(folded.to_unicode).to eq("0.000000021 × 10^-27")
      expect(formula("kg, value: 0.000000021e-27").to_unicode)
        .to eq("0.000000021 × 10^-27 kg")
    end

    it "keeps a decimal comma when the mantissa uses one" do
      folded = Unitsml::QuantityValue.coerce("1,5(25)e2").uncertainty_value

      expect(folded.to_unicode).to eq("2,5 × 10^2")
    end
  end

  describe "the number multiplication sign" do
    it "accepts rhoella's number_mult_sign constraint" do
      expect(formula("m, value: 1.5e2, number_mult_sign: ×").to_unicode)
        .to eq("1.5 × 10^2 m")
      expect(formula("m").to_unicode(value: "1.5e2", number_mult_sign: "×"))
        .to eq("1.5 × 10^2 m")
    end

    it "refuses the half-high dot" do
      %w[· ⋅ ∙].each do |sign|
        expect { formula("m").to_unicode(value: "1.5e2", number_mult_sign: sign) }
          .to raise_error(Unitsml::Errors::InvalidNumberMultSignError), sign
      end
      expect { formula("m, value: 1.5e2, number_mult_sign: ·").to_unicode }
        .to raise_error(Unitsml::Errors::InvalidNumberMultSignError)
    end

    it "refuses any other sign" do
      expect { formula("m").to_latex(value: "1.5e2", number_mult_sign: "x") }
        .to raise_error(Unitsml::Errors::InvalidNumberMultSignError)
    end
  end

  describe "plain values" do
    it "renders a digit string verbatim, exactly as before" do
      expect(formula("m, value: 25").to_unicode).to eq("25 m")
      expect(formula("m, value: 25").to_latex)
        .to eq('25 \\ensuremath{\\mathrm{m}}')
    end

    it "prefixes only the root formula's value, never a nested group's" do
      expect(formula("m/s/kg, value: 9.8").to_unicode).to eq("9.8 m·s^-1·kg")
    end
  end

  describe "invalid values" do
    it "refuses a structured value without a mantissa" do
      expect { formula("m").to_unicode(value: { exponent: 2 }) }
        .to raise_error(Unitsml::Errors::InvalidUnitEntryError)
    end

    it "refuses a non-integer exponent and non-digit uncertainty digits" do
      expect { formula("m").to_unicode(value: { mantissa: "1.5", exponent: "x" }) }
        .to raise_error(Unitsml::Errors::InvalidUnitEntryError)
      expect { formula("m").to_unicode(value: { mantissa: "1.5", exponent: 2.5 }) }
        .to raise_error(Unitsml::Errors::InvalidUnitEntryError)
      expect { formula("m").to_unicode(value: { mantissa: "1.5", uncertainty: "2a" }) }
        .to raise_error(Unitsml::Errors::InvalidUnitEntryError)
    end

    it "refuses an unknown key in the structured value" do
      expect { formula("m").to_unicode(value: { mantissa: "1.5", power: 2 }) }
        .to raise_error(Unitsml::Errors::InvalidUnitEntryError)
    end
  end
end
