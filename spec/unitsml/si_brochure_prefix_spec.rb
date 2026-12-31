# frozen_string_literal: true

require "spec_helper"

# SI Brochure (9th ed.) 5.2, 5.4.7 — prefix attachment (plurimath#644,
# slice 2): a prefix is part of the unit symbol and precedes it without a
# separator; the prefix+unit group is one inseparable, powerable symbol;
# compound prefixes are never used; a prefix never attaches to the symbol 1.
# The kilogram is the documented special case: prefixes attach to the gram
# (mg, ug), never to the prefixed kilogram (microkilogram is ug, never ukg).
RSpec.describe "SI Brochure prefix attachment" do
  def formula(input)
    Unitsml.parse("unitsml(#{input})")
  end

  describe "a prefix attaches to its unit symbol without a separator" do
    it "renders the prefixed unit as one symbol in every writer" do
      expect(formula("km").to_asciimath).to eq("km")
      expect(formula("km").to_unicode).to eq("km")
      expect(formula("km").to_html).to eq("km")
      expect(formula("km").to_mathml).to include(">km</mi>")
      expect(formula("km").to_mathml).to include('mathvariant="normal"')
      expect(formula("km").to_latex).to eq('k\\ensuremath{\\mathrm{m}}')
    end

    it "reads a two-letter prefix as one prefix symbol" do
      unit = formula("dam").value.first

      expect(unit.prefix_name).to eq("da")
      expect(unit.unit_name).to eq("m")
      expect(formula("dam").to_asciimath).to eq("dam")
    end
  end

  describe "the prefix+unit group is one inseparable, powerable symbol" do
    it "raises the whole group to the power in MathML and HTML" do
      mathml = formula("km^2").to_mathml

      expect(mathml).to match(
        %r{<msup>\s*<mi mathvariant="normal">km</mi>\s*<mn>2</mn>},
      )
      expect(formula("km^2").to_html).to eq("km<sup>2</sup>")
      expect(formula("km^2").to_asciimath).to eq("km^2")
    end

    it "keeps the prefix and the power on one root unit in XML" do
      xml = formula("km^2").to_xml

      expect(xml).to include('unit="metre" prefix="k" powerNumerator="2"')
    end
  end

  describe "the kilogram special case" do
    it "parses a prefixed mass as a prefix on the gram" do
      %w[mg ug kg].each do |input|
        unit = formula(input).value.first

        expect(unit.unit_name).to eq("g"), input
      end
      expect(formula("mg").value.first.prefix_name).to eq("m")
      expect(formula("ug").value.first.prefix_name).to eq("u")
      expect(formula("kg").value.first.prefix_name).to eq("k")
    end

    it "refuses microkilogram and every other compound prefix" do
      %w[ukg kkg mkg kkm mkm Mkm mdB].each do |input|
        expect { Unitsml.parse("unitsml(#{input})") }
          .to raise_error(Unitsml::Errors::ParseError), input
      end
    end

    it "refuses direct construction of a prefix on a prefixed symbol" do
      expect { Unitsml::Unit.new("kg", prefix: "u") }
        .to raise_error(Unitsml::Errors::PrefixAttachmentError,
                        /compound prefixes are never used/)
      expect { Unitsml::Unit.new("dB", prefix: "m") }
        .to raise_error(Unitsml::Errors::PrefixAttachmentError)
      expect { Unitsml::Unit.new("mbar", prefix: "m") }
        .to raise_error(Unitsml::Errors::PrefixAttachmentError)
    end

    it "refuses a prefix in the compose and fluent forms too" do
      expect { Unitsml.compose(units: [{ unit: "kg", prefix: "u" }]) }
        .to raise_error(Unitsml::Errors::PrefixAttachmentError)
      expect { Unitsml::Unit.new("W").unit("kg", prefix: "m") }
        .to raise_error(Unitsml::Errors::PrefixAttachmentError)
    end

    it "attaches the prefix to the unprefixed base unit" do
      unit = Unitsml::Unit.new("g", prefix: "k")

      expect(unit.xml_postprocess_name).to eq("kg")
      expect(Unitsml::Unit.new("g", prefix: "u").to_unicode).to eq("μg")
    end
  end

  describe "a prefix is never used in isolation and never attaches to 1" do
    it "refuses a bare prefix as a unit expression" do
      expect { Unitsml.parse("unitsml(k)") }
        .to raise_error(Unitsml::Errors::ParseError)
    end

    it "refuses a prefix on the unit symbol 1" do
      expect { Unitsml.parse("unitsml(k1)") }
        .to raise_error(Unitsml::Errors::ParseError)
      expect { Unitsml::Unit.new("1", prefix: "k") }
        .to raise_error(Unitsml::Errors::PrefixAttachmentError,
                        /never attaches to the symbol 1/)
      expect { Unitsml.compose(units: [{ unit: "one", prefix: "k" }]) }
        .to raise_error(Unitsml::Errors::PrefixAttachmentError)
    end

    it "keeps the hyphenated prefix definition document" do
      expect(Unitsml.parse("unitsml(k-)").to_asciimath).to eq("k")
      expect(Unitsml.parse("unitsml(k-)").to_xml).to include("<Prefix")
    end
  end
end
