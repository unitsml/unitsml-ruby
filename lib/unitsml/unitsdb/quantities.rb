# frozen_string_literal: true

module Unitsml
  module Unitsdb
    class Quantities < ::Unitsdb::Quantities
      def find_by_id(q_id)
        id_hash[q_id]
      end

      # Resolve a quantity by its human name: English names + short slug,
      # case-insensitive. Non-English synonyms are skipped (some contain
      # commas the parser's comma-metadata handling would truncate).
      def find_by_name(name)
        string = Compose.safe_string(name)
        return if string.nil? || string.strip.empty?

        name_hash[string.downcase]
      end

      private

      def id_hash
        @id_hash ||= quantities.each_with_object({}) do |quantity, object|
          quantity.identifiers.to_a.each do |identifier|
            object[identifier.id] ||= quantity
          end
        end
      end

      def name_hash
        @name_hash ||= quantities.each_with_object({}) do |quantity, object|
          name_keys(quantity).each { |key| object[key] ||= quantity }
        end
      end

      def name_keys(quantity)
        keys = [quantity.short.to_s.downcase]
        quantity.names.to_a.each do |name|
          keys << name.value.to_s.downcase if name.lang == "en"
        end
        keys
      end
    end
  end
end
