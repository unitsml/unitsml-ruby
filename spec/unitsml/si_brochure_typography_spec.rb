# frozen_string_literal: true

require "spec_helper"

# SI Brochure (9th ed.) 5.2 and 5.4.6 — unit-symbol typography (plurimath#644,
# slice 3): unit symbols are upright, never abbreviations (sec, sq. mm, cc,
# mps), never plural, never followed by a period; products use a space or the
# half-high dot and quotients a solidus or negative exponents, but "a solidus
# must not be used more than once in a given expression without brackets".
RSpec.describe "SI Brochure unit-symbol typography" do
  def formula(input)
    Unitsml.parse("unitsml(#{input})")
  end

  describe "upright unit symbols" do
    it "writes the unit symbol upright in every math writer" do
      expect(formula("m").to_mathml).to include('mathvariant="normal"')
      expect(formula("m").to_latex).to eq('\\ensuremath{\\mathrm{m}}')
      expect(formula("m").to_html).to eq("m")
      expect(formula("m").to_unicode).to eq("m")
    end
  end

  describe "abbreviations, plurals and full stops are refused" do
    %w[sec cc mps sq].each do |abbreviation|
      it "refuses the abbreviation #{abbreviation.inspect}" do
        expect { Unitsml.parse("unitsml(#{abbreviation})") }
          .to raise_error(Unitsml::Errors::ParseError)
      end
    end

    it "refuses sq. mm" do
      expect { Unitsml.parse("unitsml(sq. mm)") }
        .to raise_error(Unitsml::Errors::ParseError)
    end

    it "refuses a plural unit name and a trailing full stop" do
      %w[meters metres seconds].each do |input|
        expect { Unitsml.parse("unitsml(#{input})") }
          .to raise_error(Unitsml::Errors::ParseError), input
      end
      expect { Unitsml.parse("unitsml(m.)") }
        .to raise_error(Unitsml::Errors::ParseError)
    end

    it "refuses cc: the prefix c on the symbol c spells a forbidden abbreviation" do
      expect { Unitsml::Unit.new("c", prefix: "c") }
        .to raise_error(Unitsml::Errors::PrefixAttachmentError,
                        /forbidden unit abbreviation/)
    end

    it "keeps the pinned legacy symbol composition valid" do
      expect(Unitsml.parse("kstatfarad").to_asciimath).to eq("kstatfarad")
      expect(Unitsml.parse("kstatampere").to_asciimath).to eq("kstatampere")
    end

    it "keeps the italic natural unit itself a valid unit token" do
      unit = formula("c").value.first

      expect(unit.unit_name).to eq("c")
      expect(formula("c").to_latex).to include("mathit{c}")
    end

    it "renders a complete short name as its symbol, never mixing names" do
      expect(formula("meter/s").to_asciimath)
        .to eq(formula("m/s").to_asciimath)
    end
  end

  describe "a solidus is used at most once without brackets" do
    it "renders a repeated solidus as signed exponents instead" do
      expect(formula("m/s/kg").to_asciimath).to eq("m*s^-1*kg")
      expect(formula("m/s/kg").to_unicode).to eq("m·s^-1·kg")
      expect(formula("m//s//kg").to_asciimath).to eq("m*s^-1*kg")
      expect(formula("m//s//kg").to_unicode).to eq("m·s^-1·kg")
    end

    it "renders a bracketed quotient chain in the same signed-exponent form" do
      expect(formula("(m/s)/kg").to_asciimath).to eq("m*s^-1*kg^-1")
      expect(formula("(m/s)/kg").to_unicode).to eq("m·s^-1·kg^-1")
    end

    it "leaves the single-solidus forms unchanged" do
      expect(formula("m/s^2").to_asciimath).to eq("m/s^-2")
      expect(formula("m/s^2").to_unicode).to eq("m/s^-2")
      expect(formula("GHz//V").to_asciimath).to eq("GHz//V^-1")
      expect(formula("J/kg*K").to_asciimath).to eq("J/kg^-1*K^-1")
    end

    it "renders products with the half-high dot or space, never a slash" do
      expect(formula("m*s").to_mathml).to include("&#x22c5;")
      expect(formula("m*s").to_html).to include("&#x22c5;")
      expect(formula("m*s").to_latex).to include("\\cdot")
    end

    it "honours a caller-supplied multiplier over the rule" do
      expect(formula("m/s/kg").to_asciimath(multiplier: "/"))
        .to eq("m/s^-1/kg")
    end
  end
end
