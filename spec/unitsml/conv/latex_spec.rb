# frozen_string_literal: true

require "spec_helper"

RSpec.describe Unitsml::Parser do
  subject(:formula) do
    described_class.new(exp).parse.to_latex(
      respond_to?(:options) ? options : {},
    )
  end

  context "contains Unitsml #1 example" do
    let(:exp) { "unitsml(mm*s^((-2)))" }
    let(:expected_value) do
      'm\\ensuremath{\\mathrm{m}}\\cdot \\ensuremath{\\mathrm{s}}^(-2)'
    end

    it "returns parse tree of parsed Unitsml string" do
      expect(formula).to be_xml_equivalent_to(expected_value)
    end
  end

  context "contains Unitsml #2 example" do
    let(:exp) { "unitsml(um)" }
    let(:expected_value) { '$mu$\\ensuremath{\\mathrm{m}}' }

    it "returns parse tree of parsed Unitsml string" do
      expect(formula).to be_xml_equivalent_to(expected_value)
    end
  end

  context "contains Unitsml #3 example" do
    let(:exp) { "unitsml(degK)" }
    let(:expected_value) { '\\ensuremath{\\mathrm{^{\\circ}K}}' }

    it "returns parse tree of parsed Unitsml string" do
      expect(formula).to be_xml_equivalent_to(expected_value)
    end
  end

  context "contains Unitsml #4 example" do
    let(:exp) { "unitsml(prime)" }
    let(:expected_value) { "\\ensuremath{\\mathrm{'}}" }

    it "returns parse tree of parsed Unitsml string" do
      expect(formula).to be_xml_equivalent_to(expected_value)
    end
  end

  context "contains Unitsml #5 example" do
    let(:exp) { "unitsml(rad)" }
    let(:expected_value) { '\\ensuremath{\\mathrm{rad}}' }

    it "returns parse tree of parsed Unitsml string" do
      expect(formula).to be_xml_equivalent_to(expected_value)
    end
  end

  context "contains Unitsml #6 example" do
    let(:exp) { "unitsml(Hz)" }
    let(:expected_value) { '\\ensuremath{\\mathrm{Hz}}' }

    it "returns parse tree of parsed Unitsml string" do
      expect(formula).to be_xml_equivalent_to(expected_value)
    end
  end

  context "contains Unitsml #7 example" do
    let(:exp) { "unitsml(kg)" }
    let(:expected_value) { 'k\\ensuremath{\\mathrm{g}}' }

    it "returns parse tree of parsed Unitsml string" do
      expect(formula).to be_xml_equivalent_to(expected_value)
    end
  end

  context "contains Unitsml #8 example" do
    let(:exp) { "unitsml(m)" }
    let(:expected_value) { '\\ensuremath{\\mathrm{m}}' }

    it "returns parse tree of parsed Unitsml string" do
      expect(formula).to be_xml_equivalent_to(expected_value)
    end
  end

  context "contains Unitsml #9 example" do
    let(:exp) { "unitsml(sqrt(Hz))" }
    let(:expected_value) { '\\ensuremath{\\mathrm{Hz}}^0.5' }

    it "returns parse tree of parsed Unitsml string" do
      expect(formula).to be_xml_equivalent_to(expected_value)
    end
  end

  context "contains Unitsml #10 example" do
    let(:exp) { "unitsml(g)" }
    let(:expected_value) { '\\ensuremath{\\mathrm{g}}' }

    it "returns parse tree of parsed Unitsml string" do
      expect(formula).to be_xml_equivalent_to(expected_value)
    end
  end

  context "contains Unitsml #11 example" do
    let(:exp) { "unitsml(hp)" }
    let(:expected_value) { '\\ensuremath{\\mathrm{hp}}' }

    it "returns parse tree of parsed Unitsml string" do
      expect(formula).to be_xml_equivalent_to(expected_value)
    end
  end

  context "contains Unitsml #12 example" do
    let(:exp) { "unitsml(kg*s^((-2)))" }
    let(:expected_value) do
      'k\\ensuremath{\\mathrm{g}}\\cdot \\ensuremath{\\mathrm{s}}^(-2)'
    end

    it "returns parse tree of parsed Unitsml string" do
      expect(formula).to be_xml_equivalent_to(expected_value)
    end
  end

  context "contains Unitsml #13 example" do
    let(:exp) { "unitsml(mbar)" }
    let(:expected_value) { 'm\\ensuremath{\\mathrm{bar}}' }

    it "returns parse tree of parsed Unitsml string" do
      expect(formula).to be_xml_equivalent_to(expected_value)
    end
  end

  context "contains Unitsml #14 example" do
    let(:exp) { "unitsml(p-)" }
    let(:expected_value) { "p" }

    it "returns parse tree of parsed Unitsml string" do
      expect(formula).to be_xml_equivalent_to(expected_value)
    end
  end

  context "contains Unitsml #15 example" do
    let(:exp) { "unitsml(h-)" }
    let(:expected_value) { "h" }

    it "returns parse tree of parsed Unitsml string" do
      expect(formula).to be_xml_equivalent_to(expected_value)
    end
  end

  context "contains Unitsml #16 example" do
    let(:exp) { "unitsml(da-)" }
    let(:expected_value) { "da" }

    it "returns parse tree of parsed Unitsml string" do
      expect(formula).to be_xml_equivalent_to(expected_value)
    end
  end

  context "contains Unitsml #17 example" do
    let(:exp) { "unitsml(u-)" }
    let(:expected_value) { "$mu$" }

    it "returns parse tree of parsed Unitsml string" do
      expect(formula).to be_xml_equivalent_to(expected_value)
    end
  end

  context "contains Unitsml #18 example" do
    let(:exp) { "unitsml(A*C^3)" }
    let(:expected_value) do
      '\\ensuremath{\\mathrm{A}}\\cdot \\ensuremath{\\mathrm{C}}^3'
    end

    it "returns parse tree of parsed Unitsml string" do
      expect(formula).to be_xml_equivalent_to(expected_value)
    end
  end

  context "contains Unitsml #19 example" do
    let(:exp) { "unitsml(A/C^-3)" }
    let(:expected_value) do
      '\\ensuremath{\\mathrm{A}}\\cdot \\ensuremath{\\mathrm{C}}^3'
    end

    it "returns parse tree of parsed Unitsml string" do
      expect(formula).to be_xml_equivalent_to(expected_value)
    end
  end

  context "contains Unitsml #20 example" do
    let(:exp) { "unitsml(J/kg*K)" }
    let(:expected_value) do
      '\\ensuremath{\\mathrm{J}}\\cdot k\\ensuremath{\\mathrm{g}}^-1\\cdot \\ensuremath{\\mathrm{K}}^-1'
    end

    it "returns parse tree of parsed Unitsml string" do
      expect(formula).to be_xml_equivalent_to(expected_value)
    end
  end

  context "contains Unitsml #21 example" do
    let(:exp) { "unitsml(kg^-2)" }
    let(:expected_value) { 'k\\ensuremath{\\mathrm{g}}^-2' }

    it "returns parse tree of parsed Unitsml string" do
      expect(formula).to be_xml_equivalent_to(expected_value)
    end
  end

  context "contains Unitsml #22 example" do
    let(:exp) { "unitsml(kg*s^-2)" }
    let(:expected_value) do
      'k\\ensuremath{\\mathrm{g}}\\cdot \\ensuremath{\\mathrm{s}}^-2'
    end

    it "returns parse tree of parsed Unitsml string" do
      expect(formula).to be_xml_equivalent_to(expected_value)
    end
  end

  context "contains Unitsml #23 example" do
    let(:exp) { "unitsml(mW*cm^(-2))" }
    let(:expected_value) do
      'm\\ensuremath{\\mathrm{W}}\\cdot c\\ensuremath{\\mathrm{m}}^-2'
    end

    it "returns parse tree of parsed Unitsml string" do
      expect(formula).to be_xml_equivalent_to(expected_value)
    end
  end

  context "contains Unitsml #24 example" do
    let(:exp) { "unitsml(dim_Theta*dim_L^((2)))" }
    let(:expected_value) do
      '\\ensuremath{\\mathsf{\\Theta}}\\cdot \\ensuremath{\\mathsf{L}}^(2)'
    end

    it "returns parse tree of parsed Unitsml string" do
      expect(formula).to be_xml_equivalent_to(expected_value)
    end
  end

  context "contains Unitsml #25 example" do
    let(:exp) { "unitsml(dim_Theta^10*dim_L^((((2)))))" }
    let(:expected_value) do
      '\\ensuremath{\\mathsf{\\Theta}}^10\\cdot \\ensuremath{\\mathsf{L}}^((2))'
    end

    it "returns parse tree of parsed Unitsml string" do
      expect(formula).to be_xml_equivalent_to(expected_value)
    end
  end

  context "contains Unitsml #26 example" do
    let(:exp) { "unitsml(Hz^10*darcy^100)" }
    let(:expected_value) do
      '\\ensuremath{\\mathrm{Hz}}^10\\cdot \\ensuremath{\\mathrm{d}}^100'
    end

    it "returns parse tree of parsed Unitsml string" do
      expect(formula).to be_xml_equivalent_to(expected_value)
    end
  end

  context "contains Unitsml #27 example" do
    let(:exp) { "unitsml(kcal_IT)" }
    let(:expected_value) { 'k\\ensuremath{\\mathrm{cal_{IT}}}' }

    it "returns parse tree of parsed Unitsml string" do
      expect(formula).to be_xml_equivalent_to(expected_value)
    end
  end

  context "contains Unitsml #28 example" do
    let(:exp) { "unitsml(kcal_IT^100)" }
    let(:expected_value) { 'k\\ensuremath{\\mathrm{cal_{IT}}}^100' }

    it "returns parse tree of parsed Unitsml string" do
      expect(formula).to be_xml_equivalent_to(expected_value)
    end
  end

  context "contains Unitsml #29 example" do
    let(:exp) { "unitsml((((dim_Theta^10*(((dim_L^2)))))))" }
    let(:expected_value) do
      '\\ensuremath{\\mathsf{\\Theta}}^10\\cdot \\ensuremath{\\mathsf{L}}^2'
    end

    it "returns parse tree of parsed Unitsml string" do
      expect(formula).to be_xml_equivalent_to(expected_value)
    end
  end

  context "contains Unitsml #30 example" do
    let(:exp) { "unitsml(((((Hz^10)*darcy^100))))" }
    let(:expected_value) do
      '((\\ensuremath{\\mathrm{Hz}}^10)\\cdot \\ensuremath{\\mathrm{d}}^100)'
    end

    it "returns parse tree of parsed Unitsml string" do
      expect(formula).to be_xml_equivalent_to(expected_value)
    end
  end

  context "contains Unitsml #30 example for explicit_parenthesis: false" do
    let(:exp) { "unitsml(((Hz^10)*darcy^100))" }
    let(:expected_value) do
      '\\ensuremath{\\mathrm{Hz}}^10\\cdot \\ensuremath{\\mathrm{d}}^100'
    end
    let(:options) { { explicit_parenthesis: false } }

    it "returns parse tree of parsed Unitsml string" do
      expect(formula).to be_xml_equivalent_to(expected_value)
    end
  end

  describe "implicit extender" do
    context "implicit extender example #1 from issue#53" do
      let(:exp) { "unitsml(J(kg*K))" }
      let(:expected_value) do
        '\\ensuremath{\\mathrm{J}}(k\\ensuremath{\\mathrm{g}}\\cdot \\ensuremath{\\mathrm{K}})'
      end

      it "matches the UnitsML to LaTeX converted value" do
        expect(formula).to eq(expected_value)
      end
    end

    context "implicit extender example #2 from issue#53" do
      let(:exp) { "unitsml(J kg^-1 * K^((-1)))" }
      let(:expected_value) do
        '\\ensuremath{\\mathrm{J}}\\cdot k\\ensuremath{\\mathrm{g}}^-1\\cdot \\ensuremath{\\mathrm{K}}^(-1)'
      end

      it "matches the UnitsML to LaTeX converted value" do
        expect(formula).to eq(expected_value)
      end
    end

    context "implicit extender example #3 from issue#53" do
      let(:exp) { "unitsml(J/mol * K)" }
      let(:expected_value) do
        '\\ensuremath{\\mathrm{J}}\\cdot \\ensuremath{\\mathrm{mol}}^-1\\cdot \\ensuremath{\\mathrm{K}}^-1'
      end

      it "matches the UnitsML to LaTeX converted value" do
        expect(formula).to eq(expected_value)
      end
    end

    context "implicit extender example #4 from issue#53" do
      let(:exp) { "unitsml(J/(mol * K))" }
      let(:expected_value) do
        '\\ensuremath{\\mathrm{J}}\\cdot \\ensuremath{\\mathrm{mol}}^-1\\cdot \\ensuremath{\\mathrm{K}}^-1'
      end

      it "matches the UnitsML to LaTeX converted value" do
        expect(formula).to eq(expected_value)
      end
    end

    context "implicit extender example #5" do
      let(:exp) { "unitsml((mol * K)J)" }
      let(:expected_value) do
        '(\\ensuremath{\\mathrm{mol}}\\cdot \\ensuremath{\\mathrm{K}})\\ensuremath{\\mathrm{J}}'
      end

      it "matches the UnitsML to LaTeX converted value" do
        expect(formula).to eq(expected_value)
      end
    end

    context "implicit extender example #6" do
      let(:exp) { "unitsml((mol * K) J)" }
      let(:expected_value) do
        '(\\ensuremath{\\mathrm{mol}}\\cdot \\ensuremath{\\mathrm{K}})\\ensuremath{\\mathrm{J}}'
      end

      it "matches the UnitsML to LaTeX converted value" do
        expect(formula).to eq(expected_value)
      end
    end

    context "implicit extender example #7" do
      let(:exp) { "unitsml((mol * K)(J))" }
      let(:expected_value) do
        '(\\ensuremath{\\mathrm{mol}}\\cdot \\ensuremath{\\mathrm{K}})(\\ensuremath{\\mathrm{J}})'
      end

      it "matches the UnitsML to LaTeX converted value" do
        expect(formula).to eq(expected_value)
      end
    end

    context "implicit extender example #8" do
      let(:exp) { "unitsml((mol * K)(J*K))" }
      let(:expected_value) do
        '(\\ensuremath{\\mathrm{mol}}\\cdot \\ensuremath{\\mathrm{K}})(\\ensuremath{\\mathrm{J}}\\cdot \\ensuremath{\\mathrm{K}})'
      end

      it "matches the UnitsML to LaTeX converted value" do
        expect(formula).to eq(expected_value)
      end
    end

    context "implicit extender example #9" do
      let(:exp) { "unitsml(E_erlang(mm)*kg)" }
      let(:expected_value) do
        '\\ensuremath{\\mathrm{E}}(m\\ensuremath{\\mathrm{m}})\\cdot k\\ensuremath{\\mathrm{g}}'
      end

      it "matches the UnitsML to LaTeX converted value" do
        expect(formula).to eq(expected_value)
      end
    end

    context "implicit extender example #10" do
      let(:exp) { "unitsml(dim_Theta(dim_phi))" }
      let(:expected_value) do
        '\\ensuremath{\\mathsf{\\Theta}}(\\ensuremath{\\mathsf{\\phi}})'
      end

      it "matches the UnitsML to LaTeX converted value" do
        expect(formula).to eq(expected_value)
      end
    end

    context "implicit extender example #11" do
      let(:exp) { "unitsml((dim_Theta)dim_L)" }
      let(:expected_value) do
        '(\\ensuremath{\\mathsf{\\Theta}})\\ensuremath{\\mathsf{L}}'
      end

      it "matches the UnitsML to LaTeX converted value" do
        expect(formula).to eq(expected_value)
      end
    end

    context "implicit extender example #12" do
      let(:exp) { "unitsml(dim_Theta dim_L)" }
      let(:expected_value) do
        '\\ensuremath{\\mathsf{\\Theta}}\\cdot \\ensuremath{\\mathsf{L}}'
      end

      it "matches the UnitsML to LaTeX converted value" do
        expect(formula).to eq(expected_value)
      end
    end

    context "implicit extender example #13" do
      let(:exp) { "unitsml(dim_phi (dim_Theta dim_L))" }
      let(:expected_value) do
        '\\ensuremath{\\mathsf{\\phi}}(\\ensuremath{\\mathsf{\\Theta}}\\cdot \\ensuremath{\\mathsf{L}})'
      end

      it "matches the UnitsML to LaTeX converted value" do
        expect(formula).to eq(expected_value)
      end
    end

    context "implicit extender example #14" do
      let(:exp) { "unitsml((dim_phi(dim_I)) ((dim_Theta) dim_L))" }
      let(:expected_value) do
        '(\\ensuremath{\\mathsf{\\phi}}(\\ensuremath{\\mathsf{I}}))((\\ensuremath{\\mathsf{\\Theta}})\\ensuremath{\\mathsf{L}})'
      end

      it "matches the UnitsML to LaTeX converted value" do
        expect(formula).to eq(expected_value)
      end
    end

    context "implicit extender example #15" do
      let(:exp) { "unitsml(sqrt(dim_phi(dim_I)) ((dim_Theta) dim_L))" }
      let(:expected_value) do
        '\\ensuremath{\\mathsf{\\phi}}(\\ensuremath{\\mathsf{I}})((\\ensuremath{\\mathsf{\\Theta}})\\ensuremath{\\mathsf{L}})'
      end

      it "matches the UnitsML to LaTeX converted value" do
        expect(formula).to eq(expected_value)
      end
    end
  end

  describe "extender separator (issue#177)" do
    def latex_of(exp, options = {})
      described_class.new(exp).parse.to_latex(options)
    end

    it "separates multiplied units with the math operator, not a slash" do
      expect(latex_of("unitsml(m*s)")).to eq(
        '\\ensuremath{\\mathrm{m}}\\cdot \\ensuremath{\\mathrm{s}}',
      )
      expect(latex_of("unitsml(A*C^3)")).to eq(
        '\\ensuremath{\\mathrm{A}}\\cdot \\ensuremath{\\mathrm{C}}^3',
      )
    end

    it "keeps the signed exponents of a product" do
      expect(latex_of("unitsml(kg*m/s^2)")).to eq(
        'k\\ensuremath{\\mathrm{g}}\\cdot \\ensuremath{\\mathrm{m}}\\cdot \\ensuremath{\\mathrm{s}}^-2',
      )
      expect(latex_of("unitsml(J/kg*K)")).to eq(
        '\\ensuremath{\\mathrm{J}}\\cdot k\\ensuremath{\\mathrm{g}}^-1\\cdot \\ensuremath{\\mathrm{K}}^-1',
      )
    end

    it "still honours a caller-supplied multiplier" do
      expect(latex_of("unitsml(m*s)", multiplier: "x")).to eq(
        '\\ensuremath{\\mathrm{m}}x\\ensuremath{\\mathrm{s}}',
      )
    end
  end
end
