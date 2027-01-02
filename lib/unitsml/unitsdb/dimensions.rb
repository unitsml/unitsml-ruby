# frozen_string_literal: true

module Unitsml
  module Unitsdb
    class Dimensions < ::Unitsdb::Dimensions
      include Unitsml::Unitsdb::Finders

      def dimensions=(value)
        super(value.map { |d| Dimension.from_hash(d.to_hash) })
      end

      def find_by_vector(vector)
        vectors_hash[vector]
      end

      def find_by_id(d_id)
        id_hash[d_id]
      end

      def find_parsables_by_id(d_id)
        find_by_id(parsables[d_id])
      end

      def id_hash
        @id_hash ||= dimensions.each_with_object({}) do |dim, object|
          object[dim.id] ||= dim
        end
      end

      def vectors_hash
        @vectors_hash ||= dimensions.each_with_object({}) do |dim, object|
          object[dim.set_vector] ||= dim
        end
      end

      def parsables
        @parsables ||= dimensions.select(&:parsables).each_with_object({}) do |dimension, object|
          object.merge!(dimension.parsables)
        end
      end
    end
  end
end
