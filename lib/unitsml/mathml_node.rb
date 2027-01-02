# frozen_string_literal: true

module Unitsml
  # A lightweight MathML element used while a Formula renders MathML.
  #
  # The public per-node renderers (e.g. Unit#to_mathml) keep returning
  # Mml::V4 model objects. Inside Formula#to_mathml the tree is internal and
  # serialized immediately, so it is built from these nodes instead: no
  # Lutaml model initialization, no mapping plan, no Marshal snapshots. The
  # node mirrors the small part of the Mml::V4 interface the renderers use
  # (per-element *_value collections, element_order and value).
  class MathmlNode
    attr_accessor :value, :element_order, :ordered
    attr_reader :tag, :attrs, :values

    def initialize(tag, attributes = nil, attrs: nil, value: nil,
                   children: nil, order: nil)
      @tag = tag.to_sym
      @attrs = attrs ? attrs.dup : {}
      @value = normalize_value(value)
      @values = {}
      @element_order = nil
      @ordered = false
      if children
        load_parsed_children(children, order)
      else
        load_attributes(attributes)
      end
    end

    def method_missing(name, *args)
      method = name.to_s
      if method.end_with?("_value", "_value=")
        return handle_value_method(method, args)
      end

      super
    end

    def respond_to_missing?(name, include_private = false)
      name.to_s.end_with?("_value", "_value=") || super
    end

    # The node with the same element name, attributes and children, and the
    # given content text (Unit#to_mathml prefix composition).
    def with_content(content)
      copy = dup
      copy.instance_variable_set(:@attrs, @attrs.dup)
      copy.instance_variable_set(:@value, normalize_value(content))
      copy.instance_variable_set(:@values, @values.transform_values(&:dup))
      copy.instance_variable_set(:@element_order,
                                 @element_order && @element_order.dup)
      copy
    end

    private

    def normalize_value(content)
      return nil if content.nil?
      return content.dup if content.is_a?(Array)

      [content]
    end

    def load_attributes(attributes)
      return unless attributes

      attributes.each do |key, val|
        load_attribute(key.to_sym, val)
      end
    end

    def load_attribute(key, val)
      if key == :value
        @value = normalize_value(val)
      elsif key.to_s.end_with?("_value")
        @values[key.to_s.delete_suffix("_value").to_sym] = Array(val)
      elsif !val.nil?
        @attrs[key.to_s] = val
      end
    end

    def load_parsed_children(children, order)
      children.each do |name, list|
        tag = name.to_sym
        @values[tag] = Array(list)
      end
      @element_order = order.dup if order && !order.empty?
    end

    def handle_value_method(method, args)
      if method.end_with?("=")
        tag = method.delete_suffix("_value=").to_sym
        @values[tag] = args.first
      else
        @values[method.delete_suffix("_value").to_sym]
      end
    end
  end
end
