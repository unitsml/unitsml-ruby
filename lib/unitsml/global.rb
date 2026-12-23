# frozen_string_literal: true

module Unitsml
  # Global read-only content shared across Ractors: the raw parsed UnitsDB
  # dataset loaded through the unitsdb gem's loader. The main Ractor loads
  # and publishes it once; worker Ractors reuse the frozen hash and build
  # their own typed database inside their Context. No mutable state lives
  # here — the Context owns everything that can change.
  module Global
    RAW_UNITSDB = nil
    RAW_UNITSDB_PATH = nil

    class << self
      # Returns the shareable raw UnitsDB hash for +dir_path+, installing it
      # from the main Ractor on first use. Worker Ractors only read it; when
      # the path does not match the published dataset they return nil and
      # the caller falls back to a local load.
      def raw_unitsdb(dir_path = Unitsdb::UNITSDB_DATA_DIR)
        path = File.expand_path(dir_path.to_s).freeze
        return RAW_UNITSDB if RAW_UNITSDB && path == RAW_UNITSDB_PATH

        return unless RactorSupport.main_ractor?

        raw = Unitsdb::UNITSDB_LOADER.load(path)
        Ractor.make_shareable(raw) if defined?(Ractor)
        publish(:RAW_UNITSDB_PATH, path)
        publish(:RAW_UNITSDB, raw)
        raw
      end

      private

      # Constants are the only module-level storage readable from non-main
      # Ractors; the main Ractor replaces them wholesale.
      def publish(name, value)
        remove_const(name) if const_defined?(name, false)
        const_set(name, value)
      end
    end
  end
end
