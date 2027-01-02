# frozen_string_literal: true

module Unitsml
  module Xml
    # Emits the UnitsML XML fragments (Unit, Prefix, Dimension, Quantity)
    # directly, matching the XML the Unitsml::Model::* classes serialize
    # through Lutaml: the same element order, attribute order, two-space
    # indentation, self-closing empty elements, and text/attribute escaping.
    #
    # The model classes remain the XML readers (conversion definitions, the
    # CLI and the Ractor warmup publish their state); the formula render path
    # builds strings here instead of constructing and serializing a model
    # object per render.
    module Builder
      NAMESPACE_URI = "https://schema.unitsml.org/unitsml/1.0"

      # Model::Dimension's mapped element order.
      DIMENSION_ORDER = %w[
        Length Mass Time ElectricCurrent ThermodynamicTemperature
        AmountOfSubstance LuminousIntensity PlaneAngle
      ].freeze
      DIMENSION_RANK = DIMENSION_ORDER.each_with_index.to_h.freeze

      module_function

      def unit(dimension_url:, id:, systems:, name:, symbols:,
               root_units: nil)
        attributes = [
          ["xmlns", NAMESPACE_URI],
          ["dimensionURL", dimension_url],
          ["xml:id", id],
        ]
        children = systems.map { |system| unit_system_xml(system, 1) }
        children << unit_name_xml(name, 1)
        symbols.each { |symbol| children << unit_symbol_xml(symbol, 1) }
        children << root_units_xml(root_units, 1) if root_units
        element_xml("Unit", attributes, children, nil, 0)
      end

      def unit_system_xml(system, depth)
        attributes = [
          ["name", fetch_value(system, :name)],
          ["type", fetch_value(system, :type)],
          ["xml:lang", fetch_value(system, :lang) || "en"],
        ]
        element_xml("UnitSystem", attributes, nil, nil, depth)
      end

      def unit_name_xml(name, depth)
        element_xml("UnitName", [["xml:lang", "en"]], nil, name, depth)
      end

      def unit_symbol_xml(symbol, depth)
        type, content = symbol_fields(symbol)
        element_xml("UnitSymbol", [["type", type]], nil, content, depth)
      end

      def symbol_fields(symbol)
        return symbol if symbol.is_a?(Array)
        if symbol.is_a?(Hash)
          return [fetch_value(symbol, :type), fetch_value(symbol, :content)]
        end

        [symbol, nil]
      end

      def root_units_xml(root_units, depth)
        children = root_units.map do |root|
          attributes = [
            ["unit", fetch_value(root, :unit)],
            ["prefix", fetch_value(root, :prefix)],
            ["powerNumerator", fetch_value(root, :power_numerator)],
          ]
          element_xml("EnumeratedRootUnit", attributes, nil, nil, depth + 1)
        end
        element_xml("RootUnits", nil, children, nil, depth)
      end

      def prefix(base:, power:, id:, name:, symbols:)
        attributes = [
          ["xmlns", NAMESPACE_URI],
          ["prefixBase", base],
          ["prefixPower", power],
          ["xml:id", id],
        ]
        children = [
          element_xml("PrefixName", [["xml:lang", "en"]], nil, name, 1),
        ]
        symbols.each do |type, content|
          children << element_xml(
            "PrefixSymbol", [["type", type]], nil, content, 1
          )
        end
        element_xml("Prefix", attributes, children, nil, 0)
      end

      def dimension(id:, components:)
        children = normalized_dimension_components(components).map do |comp|
          attributes = [
            ["symbol", comp[:symbol]],
            ["powerNumerator", comp[:power]],
          ]
          element_xml(comp[:dimension], attributes, nil, nil, 1)
        end
        element_xml(
          "Dimension", [["xmlns", NAMESPACE_URI], ["xml:id", id]],
          children, nil, 0
        )
      end

      def normalized_dimension_components(components)
        by_dimension = {}
        Array(components).each do |comp|
          dimension = dimension_element_name(fetch_value(comp, :dimension))
          by_dimension[dimension] = {
            dimension: dimension,
            symbol: fetch_value(comp, :symbol),
            power: fetch_value(comp, :power),
          }
        end
        by_dimension.values.sort_by.with_index do |comp, index|
          [DIMENSION_RANK.fetch(comp[:dimension], DIMENSION_RANK.size), index]
        end
      end

      def dimension_element_name(name)
        return name.to_s if DIMENSION_RANK.key?(name.to_s)

        name.to_s.split("_").map(&:capitalize).join
      end

      def quantity(id:, quantity_type:, dimension_url:, names:)
        attributes = [
          ["xmlns", NAMESPACE_URI],
          ["xml:id", id],
          ["quantityType", quantity_type || "base"],
          ["dimensionURL", dimension_url],
        ]
        children = Array(names).map do |name|
          element_xml("QuantityName", [["xml:lang", "en"]], nil, name, 1)
        end
        element_xml("Quantity", attributes, children, nil, 0)
      end

      # One element with optional attributes, children or text content. An
      # element with neither children nor content is self-closing; empty
      # content is self-closing too, as Lutaml serializes it.
      def element_xml(name, attributes, children, content, depth)
        buffer = +("  " * depth) << "<" << name
        append_attributes(buffer, attributes)
        if children && !children.empty?
          append_children(buffer, name, children, depth)
        else
          append_content(buffer, name, content)
        end
        buffer
      end

      def append_children(buffer, name, children, depth)
        buffer << ">\n" << children.join("\n") <<
          "\n" << ("  " * depth) << "</" << name << ">"
      end

      def append_content(buffer, name, content)
        if content.nil? || content.to_s.empty?
          buffer << "/>"
        else
          buffer << ">" << escape_text(content.to_s) << "</" << name << ">"
        end
      end

      def append_attributes(buffer, attributes)
        return unless attributes

        attributes.each do |name, value|
          next if value.nil?

          buffer << " " << name << '="' << escape_attr(value.to_s) << '"'
        end
      end

      def fetch_value(hash, key)
        return nil unless hash.is_a?(Hash)

        hash.key?(key) ? hash[key] : hash[key.to_s]
      end

      def escape_text(text)
        return text unless text.match?(/[&<>]/)

        text.gsub("&", "&amp;").gsub("<", "&lt;").gsub(">", "&gt;")
      end

      def escape_attr(text)
        return text unless text.match?(/[&<>"]/)

        text.gsub("&", "&amp;").gsub("<", "&lt;")
          .gsub(">", "&gt;").gsub('"', "&quot;")
      end
    end
  end
end
