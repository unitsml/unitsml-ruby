# frozen_string_literal: true

require "htmlentities"

# htmlentities keeps its lookup tables in mutable constants; freeze them into
# Ractor-shareable data once in the main Ractor so worker Ractors can encode
# and decode entities.
if defined?(Ractor) && Ractor.respond_to?(:make_shareable)
  share_htmlentities_tables = lambda do |mod|
    mod.constants(false).each do |name|
      value = mod.const_get(name)
      if value.is_a?(Module)
        share_htmlentities_tables.call(value)
      else
        Ractor.make_shareable(value)
      end
    end
  end
  share_htmlentities_tables.call(HTMLEntities)
end

module Unitsml
  module Utility
    # Unit to dimension
    U2D = {
      "m" => { dimension: "Length", order: 1, symbol: "L" },
      "g" => { dimension: "Mass", order: 2, symbol: "M" },
      "kg" => { dimension: "Mass", order: 2, symbol: "M" },
      "s" => { dimension: "Time", order: 3, symbol: "T" },
      "A" => { dimension: "ElectricCurrent", order: 4, symbol: "I" },
      "K" => { dimension: "ThermodynamicTemperature", order: 5,
               symbol: "Theta" },
      "degK" => { dimension: "ThermodynamicTemperature", order: 5,
                  symbol: "Theta" },
      "mol" => { dimension: "AmountOfSubstance", order: 6, symbol: "N" },
      "cd" => { dimension: "LuminousIntensity", order: 7, symbol: "J" },
      "deg" => { dimension: "PlaneAngle", order: 8, symbol: "phi" },
    }.tap { |hash| hash.each_value(&:freeze) }.freeze
    # Dimesion for dim_(dimesion) input
    DIM2D = {
      "dim_L" => U2D["m"],
      "dim_M" => U2D["g"],
      "dim_T" => U2D["s"],
      "dim_I" => U2D["A"],
      "dim_Theta" => U2D["K"],
      "dim_N" => U2D["mol"],
      "dim_J" => U2D["cd"],
      "dim_phi" => U2D["deg"],
    }.freeze
    DIMS_VECTOR = %w[
      ThermodynamicTemperature
      AmountOfSubstance
      LuminousIntensity
      ElectricCurrent
      PlaneAngle
      Length
      Mass
      Time
    ].freeze

    UNKNOWN = "unknown"
    PREFIX_SYMBOL_METHODS = {
      ASCII: :to_asciimath,
      unicode: :to_unicode,
      LaTeX: :to_latex,
      HTML: :to_html,
    }.freeze

    class << self
      def unit_instance(unit)
        Unitsdb.units.find_by_symbol_id(unit)
      end

      def quantity_instance(id)
        # A quantity is resolved and silently dropped when unresolvable, so a
        # pathological id (BasicObject, or a #to_s that raises/returns nil or a
        # non-String) normalizes to nil here rather than leaking a raw
        # exception through the render path.
        string = Compose.safe_string(id)
        return if string.nil? || string.strip.empty?

        Unitsdb.quantities.find_by_id(string) ||
          Unitsdb.quantities.find_by_name(string)
      end

      def units2dimensions(units)
        norm = decompose_units_list(units)
        return if norm.any? do |u|
          u.nil? || u[:unit]&.unknown_name? || u[:prefix] == UNKNOWN
        end

        norm.map do |u|
          unit_name = u[:unit].unit_name
          {
            dimension: U2D[unit_name][:dimension],
            unit: unit_name,
            exponent: u[:unit].power_numerator || 1,
            symbol: U2D[unit_name][:symbol],
          }
        end.sort { |a, b| U2D[a[:unit]][:order] <=> U2D[b[:unit]][:order] }
      end

      def dim_id(dims)
        return nil if dims.nil? || dims.empty?

        dim_hash = dims.to_h { |h| [h[:dimension], h] }
        dims_vector = DIMS_VECTOR.map do |h|
          dim_hash.dig(h, :exponent)
        end.join(":")
        id = Unitsdb.dimensions.find_by_vector(dims_vector)&.id and return id.to_s

        "D_" + dims.map do |d|
          (U2D.dig(d[:unit], :symbol) || DIM2D.dig(d[:id], :symbol)) +
            (to_i_value(d[:exponent]) == 1 ? "" : float_to_display(d[:exponent]))
        end.join
      end

      def to_i_value(object)
        case object
        when Integer, Float then object
        when Number, Fenced then object.to_i
        end
      end

      def decompose_units_list(units)
        gather_units(units.map { |u| decompose_unit(u) }.flatten)
      end

      def decompose_unit(u)
        if u&.unit_name == "g" || snake_case(u.system_type) == "si_base"
          { unit: u, prefix: u&.prefix }
        elsif u.si_derived_bases.nil? || u.si_derived_bases.empty?
          { unit: Unit.new(UNKNOWN) }
        else
          u.si_derived_bases.each_with_object([]) do |k, object|
            prefix = if k.prefix_reference.nil?
                       u.prefix
                     else
                       combine_prefixes(k.prefix_reference, u.prefix)
                     end
            unit_name = Unitsdb.units.find_by_id(k.unit_reference.id).symbols.first.id
            exponent = (k.power&.to_i || 1) * (u.power_numerator&.to_f || 1)
            object << { prefix: prefix,
                        unit: dimension_base_unit(unit_name, exponent) }
          end
        end
      end

      # A throwaway unit used only to compute the dimension vector. Its exponent
      # is kept as the raw Numeric (bypassing Number coercion) so the vector
      # still stringifies to a Unitsdb-matchable value; it is never rendered.
      # It carries no prefix: a base unit reference may name a prefixed symbol
      # (kg for the newton's mass base), which takes no prefix of its own.
      def dimension_base_unit(unit_name, exponent)
        unit = Unit.new(unit_name)
        unit.instance_variable_set(:@power_numerator, exponent)
        unit
      end

      def gather_units(units)
        units.sort_by { |a| a[:unit]&.unit_name }.each_with_object([]) do |k, m|
          if m.empty? || m[-1][:unit]&.unit_name != k[:unit]&.unit_name
            m << k
          else
            m[-1][:unit]&.power_numerator = Number.new(numerator_value(k, m))
            m[-1] = {
              prefix: combine_prefixes(m[-1][:prefix], k[:prefix]),
              unit: m[-1][:unit],
            }
          end
        end
      end

      def numerator_value(unit_hash, unit_array)
        unit_numerator_float(unit_hash) +
          unit_numerator_float(unit_array[-1])
      end

      def unit_numerator_float(object_hash)
        object_hash[:unit]&.power_numerator&.to_f || 1
      end

      def combine_prefixes(p1, p2)
        a1 = PrefixAdapter.wrap(p1)
        a2 = PrefixAdapter.wrap(p2)
        return nil if a1.null? && a2.null?
        return a1.symbolid if a2.null?
        return a2.symbolid if a1.null?
        return UNKNOWN if a1.base != a2.base

        Unitsdb.prefixes_array.each do |prefix_name|
          candidate = PrefixAdapter.from_name(prefix_name)
          return candidate.raw if candidate.base == a1.base &&
            candidate.power == a1.power + a2.power
        end

        UNKNOWN
      end

      def unit(units, formula, dims, norm_text, name, options)
        attributes = {
          id: unit_id(norm_text),
          system: unitsystem(units),
          name: unitname(norm_text, name),
          symbol: unitsymbols(formula, options),
          root_units: rootunits(units),
        }
        attributes[:dimension_url] = "##{dim_id(dims)}" if dims
        xml = Model::Unit.new(
          **attributes,
          lutaml_register: Configuration.lutaml_register_id,
        ).to_xml
        Xml::Formatter.format_unit(xml)
      end

      def unitname(text, name)
        name ||= unit_en_name(unit_instance(text)) || text
        Model::Units::Name.new(
          name: name,
          lutaml_register: Configuration.lutaml_register_id,
        )
      end

      def unitsymbols(formula, options)
        %w[HTML MathMl].map do |lang|
          Model::Units::Symbol.new(
            type: lang,
            content: formula.public_send(:"to_#{lang.downcase}", options),
            lutaml_register: Configuration.lutaml_register_id,
          )
        end
      end

      def unitsystem(units)
        ret = []
        if units.any? { |u| !u.si_system_type? }
          ret << Model::Units::System.new(
            name: "not_SI",
            type: "not_SI",
            lutaml_register: Configuration.lutaml_register_id,
          )
        end
        if units.any?(&:si_system_type?)
          if units.size == 1
            base = units[0].downcase_system_type == "si_base"
            base = true if units[0].unit_name == "g" && units[0]&.prefix_name == "k"
          end
          ret << Model::Units::System.new(
            name: "SI",
            type: (base ? "SI_base" : "SI_derived"),
            lutaml_register: Configuration.lutaml_register_id,
          )
        end
        ret
      end

      def dimension(norm_text)
        dim_id = unit_dimension_id(unit_instance(norm_text))
        return unless dim_id

        dim_attrs = { id: dim_id }
        dimid2dimensions(dim_id)&.compact&.each { |u| dimension1(u, dim_attrs) }
        xml = Model::Dimension.new(
          dim_attrs,
          lutaml_register: Configuration.lutaml_register_id,
        ).to_xml
        xml.force_encoding("UTF-8")
      end

      def dimension1(dim, dims_hash)
        dim_name = dim[:dimension]
        dim_klass = Model::DimensionQuantities.const_get(dim_name)
        dims_hash[underscore(dim_name).to_sym] = dim_klass.new(
          symbol: dim[:symbol],
          power_numerator: float_to_display(dim[:exponent]),
          lutaml_register: Configuration.lutaml_register_id,
        )
      end

      def float_to_display(float)
        case float
        when Integer, Float
          float.to_f.round(1).to_s.sub(/\.0$/, "")
        when Number, Fenced
          float.float_to_display
        end
      end

      def dimid2dimensions(normtext)
        dims = Unitsdb.dimensions.find_by_id(normtext)
        dims&.processed_keys&.map do |processed_key|
          humanized = processed_key.split("_").map(&:capitalize).join
          next unless DIMS_VECTOR.include?(humanized)

          dim_quantity = dims.public_send(processed_key)
          {
            dimension: humanized,
            symbol: dim_quantity.symbol,
            exponent: dim_quantity.power,
          }
        end
      end

      def prefixes(units, options)
        uniq_prefixes = units.filter_map(&:prefix).uniq(&:prefix_name)
        uniq_prefixes.map do |prefix|
          prefix_xml(prefix, options)
        end.join("\n")
      end

      def prefix_xml(prefix, options)
        xml = Model::Prefix.new(
          prefix_attributes(prefix, options),
          lutaml_register: Configuration.lutaml_register_id,
        ).to_xml
        Xml::Formatter.format_prefix(xml)
      end

      def prefix_attributes(prefix, options)
        adapter = PrefixAdapter.wrap(prefix)
        {
          prefix_base: adapter.base,
          prefix_power: adapter.power,
          id: prefix_id(prefix, adapter),
          name: prefix_name(prefix, adapter),
          symbol: prefix_symbols(prefix, options),
        }
      end

      def prefix_id(prefix, adapter)
        if prefix.is_a?(Unitsml::Prefix)
          prefix.id
        else
          adapter.raw&.identifiers&.find do |i|
            i.type == "nist"
          end&.id
        end
      end

      def prefix_name(prefix, adapter)
        name_value = if prefix.is_a?(Unitsml::Prefix)
                       prefix.name
                     elsif adapter.raw.is_a?(::Unitsdb::Prefix)
                       adapter.raw.names.find { |n| n.lang == "en" }&.value
                     end
        Model::Prefixes::Name.new(
          content: name_value,
          lutaml_register: Configuration.lutaml_register_id,
        )
      end

      def prefix_symbols(prefix, options)
        adapter = PrefixAdapter.wrap(prefix)
        PREFIX_SYMBOL_METHODS.map do |type, method_name|
          Model::Prefixes::Symbol.new(
            type: type,
            content: adapter.raw&.public_send(method_name, options),
            lutaml_register: Configuration.lutaml_register_id,
          )
        end
      end

      def rootunits(units)
        return if units.size == 1 && !units[0].prefix

        enum_root_units = units.map do |unit|
          attributes = { unit: unit.enumerated_name }
          attributes[:prefix] = unit.prefix_name if unit.prefix
          unit.power_numerator && unit.power_numerator != "1" and
            attributes[:power_numerator] = unit.power_numerator.raw_value
          Model::Units::EnumeratedRootUnit.new(
            **attributes,
            lutaml_register: Configuration.lutaml_register_id,
          )
        end
        Model::Units::RootUnits.new(
          enumerated_root_unit: enum_root_units,
          lutaml_register: Configuration.lutaml_register_id,
        )
      end

      def unit_id(text)
        text = text&.gsub(/[()]/, "")
        unit = unit_instance(text)

        format_unit_id(unit, text)&.insert(0, "U_")
      end

      def format_unit_id(unit, text)
        return unit_nist_id(unit)&.gsub("'", "_") if unit

        text&.gsub("*", ".")&.gsub("^", "")
      end

      def dimension_components(dims)
        return if dims.nil? || dims.empty?

        dim_attrs = { id: dim_id(dims) }
        dims.map { |u| dimension1(u, dim_attrs) }
        xml = Model::Dimension.new(
          **dim_attrs,
          lutaml_register: Configuration.lutaml_register_id,
        ).to_xml
        xml.force_encoding("UTF-8")
      end

      def quantity(normtext, instance, dims = nil)
        unit = unit_instance(normtext)
        return unless unit_or_quantity(unit, instance)

        record = instance && quantity_instance(instance)
        # An explicit but unresolvable quantity emits nothing (silent), rather
        # than leaking the raw reference as an xml:id.
        return if instance && record.nil?

        # unit is nil for a composite; fall back to the record's own identifier
        # so a quantity without a NIST id still emits a usable xml:id.
        id = canonical_nist_id(record) || quantity_reference_id(unit) ||
          record_identifier_id(record)
        model_quantity_xml(id, quantity_dimension_url(unit, dims),
                           record&.quantity_type)
      end

      # The Quantity's dimensionURL, or nil when the dimension id cannot be
      # determined (e.g. a composite whose decomposition hits the UNKNOWN
      # sentinel) — the attribute is then omitted rather than emitting a
      # broken "#" pointer, keeping the rest of the Quantity data intact.
      def quantity_dimension_url(unit, dims)
        ref = unit ? unit_dimension_id(unit) : dim_id(dims)
        "##{ref}" if ref
      end

      def canonical_nist_id(record)
        record&.identifiers&.find { |identifier| identifier.type == "nist" }&.id
      end

      def quantity_reference_id(unit)
        return unless unit

        QuantityKind.primary_for(unit)&.id
      end

      def record_identifier_id(record)
        return unless record

        record.identifiers&.first&.id
      end

      def unit_nist_id(unit)
        return unless unit
        return unit.nist_id if unit.is_a?(Unitsml::Unitsdb::Unit)

        unit.identifiers&.find { |identifier| identifier.type == "nist" }&.id
      end

      def unit_en_name(unit)
        return unless unit
        return unit.en_name if unit.is_a?(Unitsml::Unitsdb::Unit)

        unit.names&.find { |name| name.lang == "en" }&.value
      end

      def unit_dimension_id(unit)
        return unless unit
        return unit.dimension_url if unit.is_a?(Unitsml::Unitsdb::Unit)

        unit.dimension_reference&.id ||
          quantity_dimension_id(QuantityKind.primary_for(unit)&.record)
      end

      def quantity_dimension_id(quantity)
        quantity&.dimension_reference&.id
      end

      def unit_or_quantity(unit, quantity)
        (unit && unit.quantity_references.size == 1) ||
          quantity_instance(quantity)
      end

      def model_quantity_xml(id, url, quantity_type = nil)
        attrs = {
          id: id,
          name: quantity_name(id),
          dimension_url: url,
          lutaml_register: Configuration.lutaml_register_id,
        }
        attrs[:quantity_type] = quantity_type if quantity_type
        xml = Model::Quantity.new(**attrs).to_xml
        xml.force_encoding("UTF-8")
      end

      def quantity_name(id)
        quantity_instance(id)&.names&.filter_map do |name|
          next unless name.lang == "en"

          Model::Quantities::Name.new(content: name.value,
                                      lutaml_register: Configuration.lutaml_register_id)
        end
      end

      def string_to_html_entity(string)
        HTMLEntities.new.encode(
          string.frozen? ? string : string.force_encoding("UTF-8"),
          :hexadecimal,
        )
      end

      def html_entity_to_unicode(string)
        HTMLEntities.new.decode(string)
      end

      def underscore(str)
        str.gsub(/([a-z])([A-Z])/, '\1_\2').downcase
      end

      # Ractor-safe replacement for Lutaml::Model::Utils.snake_case, whose
      # memoization writes class/module instance variables.
      def snake_case(str)
        str = str.to_s.tr(".", "_")
        return str unless /[A-Z-]|::/.match?(str)

        str.gsub("::", "/")
          .gsub(/([A-Z][A-Z]*)(?=[A-Z][a-z])|([a-z\d])(?=[A-Z])/) do
            "#{Regexp.last_match(1) || Regexp.last_match(2)}_"
          end
          .tr("-", "_")
          .downcase
      end

      def set_to_fence(set)
        return set if set.is_a?(Fenced)

        Fenced.new("(", set, ")")
      end
    end
  end
end
