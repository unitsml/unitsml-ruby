# frozen_string_literal: true

require "spec_helper"

RSpec.describe Unitsml::Global do
  around do |example|
    Unitsml::Unitsdb.reset_caches
    example.run
  ensure
    Unitsml::Unitsdb.reset_caches
  end

  describe ".raw_unitsdb" do
    it "publishes one shareable raw dataset" do
      raw = described_class.raw_unitsdb
      expect(raw).to be_frozen
      expect(Ractor.shareable?(raw)).to be(true) if defined?(Ractor)
      expect(raw["units"].length).to eq(Unitsml::Unitsdb.database.units.length)
    end

    it "is read by a worker Ractor without reloading the YAML" do
      raw = described_class.raw_unitsdb
      skip "Ractor is required" unless defined?(Ractor) &&
        Ractor.respond_to?(:new)

      expect(ractor_value(Ractor.new(raw) { |data| data["units"].length }))
        .to eq(raw["units"].length)
    end

    it "builds typed data from the shared raw dataset" do
      raw = described_class.raw_unitsdb

      expect(Unitsml::Unitsdb.database.units.length).to eq(raw["units"].length)
    end
  end
end
