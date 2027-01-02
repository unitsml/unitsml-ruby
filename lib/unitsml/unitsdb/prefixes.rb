# frozen_string_literal: true

module Unitsml
  module Unitsdb
    class Prefixes < ::Unitsdb::Prefixes
      include Unitsml::Unitsdb::Finders

      def find_by_id(p_id)
        identifiers_hash[p_id]
      end

      def find_by_symbol_name(ascii_sym)
        symbol_hash[ascii_sym]
      end

      def identifiers_hash
        @identifiers_hash ||= prefixes.each_with_object({}) do |prefix, object|
          prefix.identifiers&.each do |identifier|
            object[identifier.id] ||= prefix
          end
        end
      end

      def symbol_hash
        @symbol_hash ||= prefixes.each_with_object({}) do |prefix, object|
          prefix.symbols&.each { |symbol| object[symbol.ascii] ||= prefix }
        end
      end

      def ascii_symbols
        prefixes.each_with_object([]) do |prefix, names_array|
          symbol = prefix.symbols.map(&:ascii)
          next if symbol.empty?

          names_array.concat(symbol)
        end
      end
    end
  end
end
