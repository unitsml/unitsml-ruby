# frozen_string_literal: true

module Unitsml
  module Unitsdb
    class Dimension < ::Unitsdb::Dimension
      QUANTITY_KEYS = %i[
        length
        mass
        time
        thermodynamic_temperature
        amount_of_substance
        luminous_intensity
        plane_angle
        electric_current
      ].freeze

      attr_reader :parsables,
                  :parsable,
                  :processed_keys,
                  :vector

      def initialize(attrs)
        @quantities = {}
        @parsables = {}
        @processed_keys = []
        @parsable = false
        super
      end

      def length=(value)
        register_quantity(:length, value)
      end

      def length
        @quantities[:length]
      end

      def mass=(value)
        register_quantity(:mass, value)
      end

      def mass
        @quantities[:mass]
      end

      def time=(value)
        register_quantity(:time, value)
      end

      def time
        @quantities[:time]
      end

      def thermodynamic_temperature=(value)
        register_quantity(:thermodynamic_temperature, value)
      end

      def thermodynamic_temperature
        @quantities[:thermodynamic_temperature]
      end

      def amount_of_substance=(value)
        register_quantity(:amount_of_substance, value)
      end

      def amount_of_substance
        @quantities[:amount_of_substance]
      end

      def luminous_intensity=(value)
        register_quantity(:luminous_intensity, value)
      end

      def luminous_intensity
        @quantities[:luminous_intensity]
      end

      def plane_angle=(value)
        register_quantity(:plane_angle, value)
      end

      def plane_angle
        @quantities[:plane_angle]
      end

      def electric_current=(value)
        register_quantity(:electric_current, value)
      end

      def electric_current
        @quantities[:electric_current]
      end

      def dim_symbols
        processed_keys.flat_map do |vec|
          dimension_symbols_for(public_send(vec)).map(&:id)
        end.compact
      end

      def processed_symbol
        public_send(processed_keys.first).symbol
      end

      def set_vector
        @set_vector ||= Utility::DIMS_VECTOR.map do |h|
          public_send(Utility.underscore(h))&.power
        end.join(":")
      end

      def id
        identifiers.find { |id| id.type == "nist" }&.id
      end

      private

      def register_quantity(key, value)
        return if value.nil?

        @quantities[key] = value
        @processed_keys << key.to_s
        dim_symbols = dimension_symbols_for(value)
        return if dim_symbols.nil? || dim_symbols.empty?

        @parsable = true
        dim_symbols.each { |dim_sym| @parsables[dim_sym.id] = id }
      end

      def dimension_symbols_for(value)
        return [] if value.nil?
        return Array(value.dim_symbols) if value.is_a?(::Unitsdb::Dimension)
        return Array(value.symbols) if value.is_a?(::Unitsdb::DimensionDetails)

        []
      end
    end

    Configuration.register_model(Dimension, id: :dimension)
  end
end
