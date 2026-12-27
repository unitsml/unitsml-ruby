# frozen_string_literal: true

require "spec_helper"
require "json"
require "stringio"
require "tempfile"

RSpec.describe Unitsml::CLI do
  def run(*argv)
    out = StringIO.new
    err = StringIO.new
    status = described_class.run(argv, out: out, err: err)
    [status, out.string, err.string]
  end

  def parsed_json(*argv)
    status, out, err = run(*argv)
    raise "#{argv.inspect} exited #{status}: #{err}" unless status.zero?

    JSON.parse(out)
  end

  def run_file(xml, *argv)
    Tempfile.create(["definition", ".xml"]) do |file|
      file.write(xml)
      file.flush
      run(*argv, "--definitions", file.path)
    end
  end

  def degf_definition_xml
    <<~XML
      <Unit xmlns="https://schemas.unitsml.org/unitsml/1.0" xml:id="degF">
        <Conversions>
          <Float64ConversionFrom xml:id="degF_from_K" initialUnit="#NISTu5"
            initialAddend="-273.15" multiplicand="9" divisor="5" finalAddend="32"
            exact="true"/>
        </Conversions>
      </Unit>
    XML
  end

  def empty_unit_xml
    '<Unit xmlns="https://schemas.unitsml.org/unitsml/1.0" xml:id="x"/>'
  end

  describe "version" do
    it "prints the gem version" do
      status, out = run("version")

      expect(status).to eq(0)
      expect(out.strip).to eq(Unitsml::VERSION)
    end
  end

  describe "help" do
    it "prints the usage when called without a command" do
      status, out = run

      expect(status).to eq(0)
      expect(out).to include("Usage: unitsml COMMAND [options]")
    end

    it "prints a command's help" do
      status, out = run("help", "convert")

      expect(status).to eq(0)
      expect(out).to include("unitsml convert VALUE UNIT --to TARGET")
    end

    it "rejects an unknown command with exit 2" do
      status, _out, err = run("bogus")

      expect(status).to eq(2)
      expect(err).to include('unknown command "bogus"')
    end
  end

  describe "parse" do
    it "summarises the expression" do
      status, out = run("parse", "m/s")

      expect(status).to eq(0)
      expect(out).to include("norm_text: m/s")
      expect(out).to include("dimension:  NISTd11")
    end

    it "accepts the unitsml(...) wrapper and prints JSON" do
      payload = parsed_json("parse", "unitsml(degK)", "--json")

      expect(payload).to include(
        "expression" => "degK", "norm_text" => "degK",
        "dimension_id" => "NISTd5",
        "dimension_vector" => { "ThermodynamicTemperature" => 1 },
        "quantity_kind" => "ITS-90 temperature (K)"
      )
    end

    it "renders one format" do
      status, out = run("parse", "unitsml(degK)", "--format", "mathml")

      expect(status).to eq(0)
      expect(out).to include('<mi mathvariant="normal">°K</mi>')
    end

    it "includes the render in JSON when --format is given" do
      payload = parsed_json("parse", "unitsml(m/s)", "--format", "latex",
                            "--json")

      expect(payload["format"]).to eq("latex")
      expect(payload["render"])
        .to eq('\\ensuremath{\\mathrm{m}}\\cdot \\ensuremath{\\mathrm{s}}^-1')
    end

    it "rejects an unsupported format with exit 2" do
      status, _out, err = run("parse", "m/s", "--format", "pdf")

      expect(status).to eq(2)
      expect(err).to include("--format pdf")
    end

    it "requires an expression" do
      status, _out, err = run("parse")

      expect(status).to eq(2)
      expect(err).to include("EXPRESSION")
    end
  end

  describe "convert" do
    it "converts an exact rational and prints the result" do
      status, out = run("convert", "100", "km/h", "--to", "m/s")

      expect(status).to eq(0)
      expect(out.strip).to eq("250/9 m/s")
    end

    it "prints a decimal with --decimal" do
      status, out = run("convert", "100", "km/h", "--to", "m/s", "--decimal")

      expect(status).to eq(0)
      expect(out.strip).to eq("27.77777777777778 m/s")
    end

    it "prints JSON with both value forms" do
      status, out = run("convert", "100", "km/h", "--to", "m/s", "--json")

      expect(status).to eq(0)
      expect(JSON.parse(out)).to eq(
        "value" => "250/9", "decimal" => "27.77777777777778", "unit" => "m/s",
      )
    end

    it "accepts rational and decimal input values" do
      status, out = run("convert", "3/2", "m", "--to", "cm")
      expect(status).to eq(0)
      expect(out.strip).to eq("150/1 cm")

      status, out = run("convert", "1.5", "km", "--to", "m")
      expect(status).to eq(0)
      expect(out.strip).to eq("1500/1 m")
    end

    it "converts across dimensions with --equivalence" do
      status, out = run("convert", "500", "nm", "--to", "THz",
                        "--equivalence", "spectral")

      expect(status).to eq(0)
      expect(out.strip).to eq("149896229/250000 THz")
    end

    it "applies a Float64ConversionFrom definition from an XML file" do
      status, out = run_file(degf_definition_xml, "convert", "20", "degC",
                             "--to", "degF")

      expect(status).to eq(0)
      expect(out.strip).to eq("68/1 degF")
    end

    it "rejects a definition file without a conversion" do
      status, _out, err = run_file(empty_unit_xml, "convert", "20", "degC",
                                   "--to", "degF")

      expect(status).to eq(2)
      expect(err).to include("--definitions needs a Unit xml:id")
    end

    it "reports a conversion error with exit 1" do
      status, _out, err = run("convert", "1", "m", "--to", "s")

      expect(status).to eq(1)
      expect(err).to include("dimension mismatch")
    end

    it "rejects an unknown equivalence with exit 2" do
      status, _out, err = run("convert", "1", "m", "--to", "s",
                              "--equivalence", "thermal")

      expect(status).to eq(2)
      expect(err).to include("--equivalence thermal")
    end

    it "requires --to" do
      status, _out, err = run("convert", "1", "m")

      expect(status).to eq(2)
      expect(err).to include("--to")
    end
  end

  describe "lookup" do
    it "finds a unit by symbol id" do
      status, out = run("lookup", "degK")

      expect(status).to eq(0)
      expect(out).to include("unit:      kelvin")
      expect(out).to include("symbols:   K, degK")
      expect(out).to include("ids:       nist:NISTu5, unitsml:u:kelvin")
      expect(out).to include("root:      true")
    end

    it "finds a unit by name and prints JSON" do
      payload = parsed_json("lookup", "kelvin", "--json")

      expect(payload).to include(
        "collection" => "units", "names" => ["kelvin"],
        "symbols" => ["K", "degK"],
        "quantity_kind" => "ITS-90 temperature (K)",
        "root" => true
      )
    end

    it "finds a prefix by symbol and by name" do
      %w[k kilo].each do |query|
        status, out = run("lookup", query, "--prefixes")

        expect(status).to eq(0)
        expect(out).to include("prefix:    kilo")
        expect(out).to include("symbols:   k")
        expect(out).to include("value:     10^3")
      end
    end

    it "finds a quantity" do
      status, out = run("lookup", "work", "--quantities")

      expect(status).to eq(0)
      expect(out).to include("quantity:  work")
      expect(out).to include("dimension: NISTd15")
    end

    it "finds a dimension by id and by name" do
      status, out = run("lookup", "NISTd15", "--dimensions")
      expect(status).to eq(0)
      expect(out).to include("dimension: NISTd15")
      expect(out).to include("short:     energy")

      status, out = run("lookup", "energy", "--dimensions")
      expect(status).to eq(0)
      expect(out).to include("dimension: NISTd15")
    end

    it "exits 1 when nothing matches" do
      status, _out, err = run("lookup", "nope")

      expect(status).to eq(1)
      expect(err).to include('no units record matches "nope"')
    end
  end
end
