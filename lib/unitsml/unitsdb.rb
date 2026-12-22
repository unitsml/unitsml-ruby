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

    CACHE_SLOT = :__unitsml_unitsdb_cache__

    class << self
      def units
        cache[:units] ||= Units.new(
          units: database.units,
          lutaml_register: Configuration.context.id,
        )
      end

      def prefixes
        cache[:prefixes] ||= Prefixes.new(
          prefixes: database.prefixes,
          lutaml_register: Configuration.context.id,
        )
      end

      def dimensions
        cache[:dimensions] ||= Dimensions.new(
          dimensions: database.dimensions,
          lutaml_register: Configuration.context.id,
        )
      end

      def quantities
        cache[:quantities] ||= Quantities.new(
          quantities: database.quantities,
          lutaml_register: Configuration.context.id,
        )
      end

      def prefixes_array
        cache[:prefixes_array] ||= prefixes.ascii_symbols.sort_by(&:length)
      end

      def prefixes_by_size(size)
        sized = cache[:sized_prefixes] ||= {}
        return sized[size] if sized.key?(size)

        sized[size] = prefixes_array.select { |p| p.size == size }
      end

      def database
        cache[:database] ||= load_database
      end

      def reset_caches
        Thread.current[CACHE_SLOT] = nil
      end

      private

      def cache
        Thread.current[CACHE_SLOT] ||= {}
      end


      # Delegates to the upstream loader, falling back to the UnitsML
      # Database subclass when the upstream cannot satisfy the request
      # (e.g. context substitution not yet wired up). Both paths load
      # from `Unitsdb.data_dir` — the upstream `Unitsdb.database` calls
      # `Database.from_db(data_dir, ...)` internally, and so does the
      # fallback.
      def load_database
        context_id = Configuration.context.id

        ::Unitsdb.database(context: context_id)
      rescue ::Unitsdb::Errors::DatabaseNotFoundError,
             ::Unitsdb::Errors::DatabaseFileNotFoundError
        Database.from_db(database_path, context: context_id)
      end

      def database_path
        ::Unitsdb.data_dir
      end
    end
  end
end
