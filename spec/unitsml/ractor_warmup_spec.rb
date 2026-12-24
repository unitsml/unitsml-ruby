# frozen_string_literal: true

require "spec_helper"

RSpec.describe Unitsml::RactorWarmup do
  # The seeds Lutaml compiles per register are the published state a worker
  # reads; their names are the contract Lutaml's own error message points at.
  # The lookup follows inheritance because a UnitsML subclass reuses the seed
  # of the UnitsDB superclass it configures.
  def compiled_seed?(klass, register)
    klass.method_defined?(:"__init_state_defaults_#{register}")
  end

  def warm_and_render_in_worker
    # Ractor blocks cannot close over example-group state, so the class is
    # named directly.
    Ractor.new do
      Unitsml::RactorWarmup.warm! # rubocop:disable RSpec/DescribedClass
      Unitsml.parse("unitsml(km/s)").to_xml.bytesize
    end
  end

  def plurimath_in_worker
    Ractor.new { Unitsml.parse("unitsml(km/s)").to_plurimath.to_asciimath }
  end

  describe ".warm!" do
    it "publishes the MathML element state on the :mml_v4 register" do
      expect(compiled_seed?(Mml::V4::Mi, :mml_v4)).to be(true)
      expect(compiled_seed?(Mml::V4::Mfrac, :mml_v4)).to be(true)
    end

    it "publishes the UnitsML model state on the register a worker resolves" do
      expect(compiled_seed?(Unitsml::Model::Unit, :default)).to be(true)
      expect(compiled_seed?(Unitsml::Model::Dimension, :default)).to be(true)
    end

    it "publishes the UnitsDB model state the UnitsML subclasses build on" do
      expect(compiled_seed?(Unitsdb::Unit, :default)).to be(true)
      expect(compiled_seed?(Unitsml::Unitsdb::Unit, :default)).to be(true)
    end

    it "resolves every Unitsml autoload before a worker can" do
      Unitsml.constants(false).each do |name|
        expect(Unitsml.autoload?(name)).to(
          be_nil, "#{name} is still an autoload"
        )
      end
    end

    it "is idempotent" do
      expect { described_class.warm! }.not_to(
        change { $LOADED_FEATURES.size },
      )
    end

    it "publishes global read-only content and no mutable state" do
      # The raw dataset is published for every Ractor; the typed database a
      # Ractor builds from it stays in that Ractor's Context.
      raw = Unitsml::Global.raw_unitsdb(Unitsml::Unitsdb::UNITSDB_DATA_DIR)
      expect(Ractor.shareable?(raw)).to be(true)
      expect(Ractor.shareable?(Unitsml::Unitsdb.database)).to be(false)
    end

    it "is a no-op from a worker Ractor" do
      skip_unsupported_worker_ractor!

      expect(ractor_value(warm_and_render_in_worker)).to be > 0
    end
  end

  describe "Unitsml.warm_for_ractors!" do
    it "warms the Plurimath engine for worker Ractors" do
      skip_unsupported_worker_ractor!

      Unitsml.warm_for_ractors!(plurimath: true)

      expect(ractor_value(plurimath_in_worker)).to eq(
        Unitsml.parse("unitsml(km/s)").to_plurimath.to_asciimath,
      )
    end
  end
end
