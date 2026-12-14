# frozen_string_literal: true

module Unitsml
  module Unitsdb
    class Units < ::Unitsdb::Units
      include Unitsml::Unitsdb::Finders

      def find_by_id(u_id)
        find_first_through(units, via: :identifiers, field: :id, value: u_id)
      end

      def find_by_reference_uri(uri)
        units.find do |unit|
          unit.references&.any? { |ref| ref.uri == uri }
        end
      end

      def find_by_name(u_name)
        find_first_through(current_first, via: :symbols, field: :id, value: u_name)
      end

      def filtered
        @filtered ||= symbols_ids.reject do |unit|
          %r{\*|\^|/|^1$}.match?(unit) || find_by_symbol_id(unit).prefixed
        end
      end

      def prefixed_symbols
        @prefixed_symbols ||= symbols_ids.select do |unit|
          find_by_symbol_id(unit).prefixed && !%r{\*|\^|/|^1$}.match?(unit)
        end
      end

      def find_by_symbol_id(sym_id)
        symbols_hash[sym_id]
      end

      def symbols_ids
        symbols_hash.keys
      end

      def symbols_hash
        # Reversed so the current units overwrite a historic claim: the
        # hash's last write wins, so the current units must write last
        # (the order within current entries is unchanged).
        @symbols_hash ||= current_first.reverse.each_with_object({}) do |unit, object|
          unit.symbols&.each { |unit_sym| object[unit_sym.id] = unit }
        end
      end

      # A dated realization of a unit (unitsdb `status: historic`) carries
      # the symbol of the unit it realized, so the unit in force has to
      # win the symbol: the units in file order, the historic ones last.
      # A unitsdb model older than the field reads every unit as current.
      def current_first
        @current_first ||= units.reject { |unit| historic?(unit) } +
                           units.select { |unit| historic?(unit) }
      end

      def historic?(unit)
        unit.class.attributes.key?(:status) && unit.status == "historic"
      end
    end

    Configuration.register_model(Units, id: :units)
  end
end
