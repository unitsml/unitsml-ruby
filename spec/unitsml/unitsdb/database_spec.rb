# frozen_string_literal: true

RSpec.describe Unitsml::Unitsdb::Database do
  describe ".from_db" do
    before do
      allow(Unitsdb::Database)
        .to receive(:from_db).and_return(:loaded_database)
    end

    it "delegates to the parent database loader" do
      result = described_class.from_db("/tmp/unitsdb",
                                       context: :unitsml_ruby)

      expect(result).to eq(:loaded_database)
      expect(Unitsdb::Database).to have_received(:from_db).with(
        "/tmp/unitsdb", context: :unitsml_ruby
      )
    end
  end

  describe Unitsml::Unitsdb, ".database" do
    let(:context) { Struct.new(:id).new(:unitsml_ruby) }

    around do |example|
      described_class.reset_caches
      example.run
      described_class.reset_caches
    end

    before do
      allow(Unitsml::Configuration).to receive(:context).and_return(context)
    end

    context "when unitsdb-ruby exposes a database loader" do
      before do
        allow(Unitsdb).to receive(:database).and_return(:unitsdb_database)
      end

      it "uses the unitsdb-ruby loader with the UnitsML context" do
        expect(described_class.database).to eq(:unitsdb_database)
        expect(Unitsdb).to have_received(:database).with(
          context: :unitsml_ruby,
        )
      end
    end

    context "when unitsdb-ruby cannot load its packaged data directory" do
      before do
        allow(Unitsdb).to receive(:database).and_raise(
          Unitsdb::Errors::DatabaseNotFoundError,
        )
        allow(described_class)
          .to receive(:database_path)
          .and_return("/tmp/fallback-unitsdb")
        allow(Unitsml::Unitsdb::Database)
          .to receive(:from_db)
          .and_return(:fallback_database)
      end

      it "falls back to the UnitsML database wrapper with the same context" do
        expect(described_class.database).to eq(:fallback_database)
        expect(Unitsml::Unitsdb::Database).to have_received(:from_db).with(
          "/tmp/fallback-unitsdb",
          context: :unitsml_ruby,
        )
      end
    end
  end
end
