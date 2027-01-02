# frozen_string_literal: true

module Unitsml
  module Unitsdb
    class Units < ::Unitsdb::Units
      include Unitsml::Unitsdb::Finders

      def find_by_id(u_id)
        identifiers_hash[u_id]
      end

      def find_by_reference_uri(uri)
        reference_uri_hash[uri]
      end

      def find_by_name(u_name)
        # symbols_hash already resolves current-over-historic precedence in
        # the same order the previous linear scan of current_first used.
        symbols_hash[u_name]
      end

      def find_by_short(short)
        short_hash[short]
      end

      # The source MathML for one unit symbol, wrapped in an mrow when the
      # symbol's MathML has sibling root elements. Cached per collection so a
      # render does not re-parse the same symbol fragment for every formula.
      def unit_mathml(unit_name)
        mathml_cache = (@unit_mathml_cache ||= {})
        return mathml_cache[unit_name] if mathml_cache.key?(unit_name)

        mathml_cache[unit_name] = compute_unit_mathml(unit_name)
      end

      def compute_unit_mathml(unit_name)
        unit = find_by_name(unit_name)
        source = unit&.symbols&.find { |symbol| symbol.id == unit_name }&.mathml
        wrapped = "<mrow>#{source}</mrow>"
        ::Moxml.parse(wrapped).root.elements.size > 1 ? wrapped : source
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
        @symbols_hash ||=
          current_first.reverse.each_with_object({}) do |unit, object|
            unit.symbols&.each { |unit_sym| object[unit_sym.id] = unit }
          end
      end

      def identifiers_hash
        @identifiers_hash ||= units.each_with_object({}) do |unit, object|
          unit.identifiers&.each { |identifier| object[identifier.id] ||= unit }
        end
      end

      def short_hash
        @short_hash ||= units.each_with_object({}) do |unit, object|
          object[unit.short] ||= unit
        end
      end

      def reference_uri_hash
        @reference_uri_hash ||= units.each_with_object({}) do |unit, object|
          unit.references&.each { |ref| object[ref.uri] ||= unit }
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
  end
end
