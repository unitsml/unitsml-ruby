# frozen_string_literal: true

require "spec_helper"

RSpec.describe Unitsml::Ucum do
  def to_ucum(text)
    Unitsml.to_ucum(Unitsml.parse(text))
  end

  def round_trip(code)
    Unitsml.to_ucum(Unitsml.from_ucum(code))
  end

  describe ".to_ucum" do
    it "composes the code from unit and prefix codes, as a product of powers" do
      expect(to_ucum("kg*m/s^2")).to eq("kg.m.s-2")
      expect(to_ucum("km/h")).to eq("km.h-1")
      expect(to_ucum("(m/s)*kg")).to eq("m.s-1.kg")
    end

    it "keeps a prefixed unit as its prefix code and unit code" do
      expect(to_ucum("MHz")).to eq("MHz")
      expect(to_ucum("um")).to eq("um")
    end

    it "writes the UCUM code of the unit behind a symbol" do
      expect(to_ucum("degC")).to eq("Cel")
      expect(to_ucum("degK")).to eq("K")
      expect(to_ucum("byte")).to eq("By")
    end

    it "writes a power as a plain exponent" do
      expect(to_ucum("m^2")).to eq("m2")
      expect(to_ucum("m^2/s")).to eq("m2.s-1")
    end

    it "refuses a root, a dimension and a fractional power" do
      expect { to_ucum("sqrt(Hz)") }
        .to raise_error(Unitsml::Errors::UcumError, /Cannot express Sqrt/)
      expect { to_ucum("m^(1/2)") }
        .to raise_error(Unitsml::Errors::UcumError, /exponents are integers/)
      expect { Unitsml.to_ucum(Unitsml.compose(dimensions: ["dim_L"])) }
        .to raise_error(Unitsml::Errors::UcumError, /Cannot express Dimension/)
    end

    it "refuses a unit without a UCUM code" do
      expect { to_ucum("rem") }.to raise_error(
        Unitsml::Errors::UcumError, /No UCUM code for the unit "rem"/
      )
    end
  end

  describe ".from_ucum" do
    it "reads a product with negative exponents" do
      formula = Unitsml.from_ucum("kg.m.s-2")

      expect(formula.norm_text).to eq("kg*m*s^-2")
      expect(formula.to_asciimath).to eq("kg*m*s^-2")
    end

    it "reads a solidus as the opposite exponent" do
      expect(Unitsml.from_ucum("km/h").norm_text).to eq("km*h^-1")
      expect(Unitsml.from_ucum("kg.m/s2").norm_text).to eq("kg*m*s^-2")
    end

    it "reads a prefix code before a unit code, longest match first" do
      expect(Unitsml.from_ucum("MHz").norm_text).to eq("MHz")
      expect(Unitsml.from_ucum("um").norm_text).to eq("um")
      expect(Unitsml.from_ucum("min").norm_text).to eq("min")
      expect(Unitsml.from_ucum("cd").norm_text).to eq("cd")
      expect(Unitsml.from_ucum("dam").norm_text).to eq("dam")
    end

    it "reads a UCUM code back to the UnitsML symbol" do
      expect(Unitsml.from_ucum("Cel").norm_text).to eq("degC")
      expect(Unitsml.from_ucum("[degF]").norm_text).to eq("degF")
    end

    it "reads an exponent written after the atom" do
      expect(Unitsml.from_ucum("m2").norm_text).to eq("m^2")
      expect(Unitsml.from_ucum("[degF]2").norm_text).to eq("degF^2")
    end

    it "round-trips through to_ucum" do
      %w[kg.m.s-2 km.h-1 MHz Cel [degF] m2 um min].each do |code|
        expect(round_trip(code)).to eq(code)
      end
    end

    it "produces a formula the other renders agree with" do
      formula = Unitsml.from_ucum("kg.m.s-2")

      expect(formula.to_latex).to eq(Unitsml.parse("kg*m/s^2").to_latex)
      quantity = Unitsml::Quantity.new(value: 1, unit: formula)
      expect(quantity.convert_to("N").value).to eq(1)
    end

    it "refuses an unknown unit and a numeric factor" do
      expect { Unitsml.from_ucum("bogus") }
        .to raise_error(Unitsml::Errors::UcumError, /Unknown UCUM unit "bogus"/)
      expect { Unitsml.from_ucum("10*3.m") }
        .to raise_error(Unitsml::Errors::UcumError, /Unknown UCUM unit "10\*"/)
    end

    it "refuses a broken atom and an empty code" do
      expect { Unitsml.from_ucum("[degF") }
        .to raise_error(Unitsml::Errors::UcumError, /Unterminated UCUM atom/)
      expect { Unitsml.from_ucum("") }
        .to raise_error(Unitsml::Errors::UcumError, /Empty UCUM code/)
    end
  end

  describe "an explicit Context" do
    it "resolves the codes through that Context" do
      context = Unitsml::Context.new

      expect(Unitsml.to_ucum(Unitsml.parse("km/h"), context: context))
        .to eq("km.h-1")
      expect(Unitsml.from_ucum("km/h", context: context).norm_text)
        .to eq("km*h^-1")
    end
  end
end
