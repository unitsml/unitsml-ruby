# frozen_string_literal: true

require "unitsdb"

module Unitsml
  module Unitsdb
    autoload :Database, "unitsml/unitsdb/database"
    autoload :DimensionDetails, "unitsml/unitsdb/dimension_details"
    autoload :Finders, "unitsml/unitsdb/finders"
    autoload :PrefixReference, "unitsml/unitsdb/prefix_reference"
    autoload :Dimension, "unitsml/unitsdb/dimension"
    autoload :Dimensions, "unitsml/unitsdb/dimensions"
    autoload :Unit, "unitsml/unitsdb/unit"
    autoload :Units, "unitsml/unitsdb/units"
    autoload :Prefixes, "unitsml/unitsdb/prefixes"
    autoload :Quantities, "unitsml/unitsdb/quantities"

    UNITSDB_DATA_DIR = ::Unitsdb.data_dir.dup.freeze
    UNITSDB_LOADER = ::Unitsdb::Database::Loader

    class << self
      def units(context: nil)
        Context.with(context) do
          cache[:units] ||= begin
            source = database.units
            unless Configuration.main_ractor?
              source = source.map do |unit|
                unit.is_a?(Unit) ? unit : Unit.from_hash(unit.to_hash)
              end
            end
            Units.new(
              units: source,
              lutaml_register: Configuration.lutaml_register_id,
            )
          end
        end
      end

      def prefixes(context: nil)
        Context.with(context) do
          cache[:prefixes] ||= Prefixes.new(
            prefixes: database.prefixes,
            lutaml_register: Configuration.lutaml_register_id,
          )
        end
      end

      def dimensions(context: nil)
        Context.with(context) do
          cache[:dimensions] ||= Dimensions.new(
            dimensions: database.dimensions,
            lutaml_register: Configuration.lutaml_register_id,
          )
        end
      end

      def quantities(context: nil)
        Context.with(context) do
          cache[:quantities] ||= Quantities.new(
            quantities: database.quantities,
            lutaml_register: Configuration.lutaml_register_id,
          )
        end
      end

      def prefixes_array(context: nil)
        Context.with(context) do
          cache[:prefixes_array] ||= prefixes.ascii_symbols.sort_by(&:length)
        end
      end

      def prefixes_by_size(size, context: nil)
        Context.with(context) do
          sized = cache[:sized_prefixes] ||= {}
          return sized[size] if sized.key?(size)

          sized[size] = prefixes_array.select { |p| p.size == size }
        end
      end

      def database(context: nil)
        Context.with(context) do
          cache[:database] ||= begin
            Global.raw_unitsdb(UNITSDB_DATA_DIR) if Configuration.main_ractor?
            load_database
          end
        end
      end

      def reset_caches(context: nil)
        Context.with(context) { Context.current.reset_unitsdb_cache }
      end

      private

      def cache
        Context.current.unitsdb_cache
      end

      # Delegates to the upstream loader, falling back to the UnitsML
      # Database subclass when the upstream cannot satisfy the request
      # (e.g. context substitution not yet wired up). Both paths load
      # from `Unitsdb.data_dir` — the upstream `Unitsdb.database` calls
      # `Database.from_db(data_dir, ...)` internally, and so does the
      # fallback.
      def load_database
        unless Configuration.main_ractor?
          raw = Global.raw_unitsdb(database_path)
          return Database.from_hash(raw || UNITSDB_LOADER.load(database_path))
        end

        context_id = Configuration.context.id

        ::Unitsdb.database(context: context_id)
      rescue ::Unitsdb::Errors::DatabaseNotFoundError,
             ::Unitsdb::Errors::DatabaseFileNotFoundError
        Database.from_db(database_path, context: context_id)
      end

      def database_path
        return ::Unitsdb.data_dir if Configuration.main_ractor?

        UNITSDB_DATA_DIR
      end
    end
  end
end
