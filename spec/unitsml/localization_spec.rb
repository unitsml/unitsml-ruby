# frozen_string_literal: true

require "spec_helper"
require "json"

RSpec.describe Unitsml::Localization do
  let(:corpus) { described_class.corpus }

  # Synthesize the parsed-unit shape the adapter consumes, from the
  # corpus vector's unitsdb identity — the reverse of the adapter.
  def unit_from(identity)
    record = Unitsml::Unitsdb.units.find_by_id(identity["unit"])
    prefix = prefix_from(identity["prefix"])
    power = identity["power"]&.to_i
    unit = Unitsml::Unit.new(record.symbols.first.id, power, prefix: prefix)
    unit.unit_instance == record ? unit : pinned_unit(record, power, prefix)
  end

  def prefix_from(prefix_id)
    return unless prefix_id

    symbol = Unitsml::Unitsdb.prefixes.find_by_id(prefix_id).symbols.first.ascii
    Unitsml::Prefix.new(symbol)
  end

  # A few units share a symbol with another unit in the bundled unitsdb
  # data (for example u:scandinavian_mile and u:mil (length) both claim
  # "mil"); the symbol lookup resolves the other claimant, so pin the
  # record the corpus vector names.
  def pinned_unit(record, power, prefix)
    pinned = record
    Class.new(Unitsml::Unit) do
      define_method(:unit_instance) { pinned }
    end.new(record.symbols.first.id, power, prefix: prefix)
  end

  describe "identity adapter" do
    it "maps a parsed prefixed unit to its unitsdb identity" do
      unit = Unitsml.parse("unitsml(km)").extract_units(Unitsml.parse("unitsml(km)").value).first
      expect(described_class.identity(unit).key).to eq("p:kilo*u:meter")
    end

    it "splits a formula into a quotient of products on unit identities" do
      expression = described_class.expression(Unitsml.parse("unitsml(kg*m/s^2)"))
      expect(expression.numerator.map(&:key)).to eq(["p:kilo*u:gram", "u:meter"])
      expect(expression.denominator.map(&:key)).to eq(["u:second^2"])
    end
  end

  describe "localized rendering through the corpus" do
    it "renders a parsed unit's display name per locale and width" do
      formula = Unitsml.parse("unitsml(cm)")
      form = corpus.forms.find do |candidate|
        candidate.identity.unit == "u:meter" && candidate.identity.prefix == "p:centi" &&
          candidate.locale == "en" && candidate.width == "long"
      end
      expect(described_class.display_name(formula, locale: "en", width: :long)).to eq(form.display_name)
    end

    it "renders a number and unit with the model's plural category" do
      formula = Unitsml.parse("unitsml(cm)")
      expect(described_class.format(formula, number: "2", plural_category: :other, locale: "en", width: :long)).to eq("2 centimeters")
    end
  end

  describe "corpus replay against the reference runtime" do
    it "replays every format vector through the adapter and matches the reference" do
      vectors = JSON.parse(File.read(File.join(described_class.corpus_dir, "index.json")))["vectors"]["format"]
      failures = vectors.filter_map do |vector|
        unit = unit_from(vector["identity"])
        rendered = described_class.format(
          unit, number: vector["number"], plural_category: vector["plural_category"].to_sym,
          locale: vector["locale"], width: vector["width"].to_sym
        )
        "#{vector['identity']} #{vector['locale']}: #{rendered.inspect} != #{vector['expected'].inspect}" unless rendered == vector["expected"]
      end
      expect(failures).to be_empty
    end
  end
end
