# frozen_string_literal: true

require "mml"
require "htmlentities"

module Unitsml
  class Formula
    include MathmlHelper
    include Compose::Composable
    include ContextAware

    attr_accessor :value, :explicit_value, :root, :norm_text

    # The SI Brochure number-unit spacing law (plurimath#644, slice 1): a
    # space always separates the numerical value from its unit — the space
    # reads as a multiplication sign — except the plane-angle units
    # (degree, arcminute, arcsecond), whose symbols attach directly
    # ("30° 22′ 8″"). Degree Celsius keeps its space ("30.2 °C"), so the
    # exception is decided by the unit's symbol id, never by the leading
    # glyph.
    PLANE_ANGLE_UNIT_IDS = %w[deg arcmin arcsec ' '' prime double_prime].freeze

    # context: the Context this formula resolves against; the current one
    # when omitted. Every renderer runs in it, so a formula parsed under an
    # explicit Context keeps rendering against that Context's UnitsDB data
    # and registers after the parse block (unitsml-ruby#166).
    def initialize(value = [],
                   explicit_value: nil,
                   root: false,
                   orig_text: nil,
                   norm_text: nil,
                   context: nil)
      own_context(context)
      @value = value
      @explicit_value = explicit_value
      @root = root
      @orig_text = orig_text
      @norm_text = norm_text
    end

    def ==(other)
      self.class == other.class &&
        value == other&.value &&
        explicit_value == other&.explicit_value &&
        root == other.root
    end

    def to_mathml(options = {})
      within_own_context do
        guard_renderable!
        options = update_options(options)
        return composed_mathml(options) unless root

        with_fast_nodes { root_mathml(options) }
      end
    end

    def to_latex(options = {})
      within_own_context do
        guard_renderable!
        flat_render(:to_latex, " ", options)
      end
    end

    def to_asciimath(options = {})
      within_own_context do
        guard_renderable!
        flat_render(:to_asciimath, " ", solidus_safe_options(options, "*"))
      end
    end

    def to_html(options = {})
      within_own_context do
        guard_renderable!
        flat_render(:to_html, "&#xa0;", options)
      end
    end

    def to_unicode(options = {})
      within_own_context do
        guard_renderable!
        flat_render(:to_unicode, " ", solidus_safe_options(options, "·"))
      end
    end

    def to_xml(options = {})
      within_own_context do
        guard_renderable!
        options = update_options(options)
        if (dimensions_array = extract_dimensions(value)).any?
          dimensions(sort_dims(dimensions_array), options)
        elsif /-$/.match?(@orig_text)
          prefixes(options)
        else
          units(options)
        end
      end
    end

    def to_plurimath(options = {})
      within_own_context do
        guard_renderable!
        ensure_plurimath_defined!
        options = update_options(options)
        if @orig_text.match?(/-$/)
          Plurimath::Math.parse(to_asciimath(options), :asciimath)
        else
          Plurimath::Math.parse(
            compact_mathml_for_plurimath(to_mathml(options)), :mathml
          )
        end
      end
    end

    def dimensions_extraction
      extract_dimensions(value)
    end

    # A composed Formula contributes its already-interleaved term list (the
    # Composable default of [self] is only right for a single leaf).
    def composable_terms
      value
    end

    private

    # A composed term list must not dangle on a separator or place two
    # separators together ("W/", "W/*"); such a term list has no valid
    # rendering. The parser never builds these — only a raw extender chain
    # (#extender/#ext or an Extender operand) can — so this only ever fires on
    # compose misuse. Walks nested Formula/Fenced/Sqrt so a separator misplaced
    # inside a group is caught too, regardless of the render path taken.
    def guard_renderable!(node = value)
      if node.is_a?(Array)
        reject_misplaced_extenders!(node)
        node.each { |term| guard_renderable!(term) }
      elsif renderable_container?(node)
        guard_container!(node.value)
      end
    end

    # SI Brochure (9th ed.) 5.2 and 5.4.6: "A solidus must not be used more
    # than once in a given expression without brackets to remove ambiguities."
    # The flat writers that spell division with a solidus (AsciiMath, Unicode)
    # render the expression as a product of signed exponents instead when the
    # tree uses more than one division extender: m/s/kg becomes m*s^-1*kg
    # (AsciiMath) / m·s^-1·kg (Unicode) rather than a second solidus. A
    # caller-supplied multiplier is left alone.
    def solidus_safe_options(options, product_glyph)
      return options unless division_extender_count(value) > 1
      return options if options[:multiplier] || explicit_value&.dig(:multiplier)

      options.merge(multiplier: product_glyph)
    end

    # Division extenders in one ungrouped expression. A Fenced group is
    # bracketed, so solidi inside it do not count against the expression.
    def division_extender_count(node = value)
      case node
      when Array then node.sum { |term| division_extender_count(term) }
      when Extender then %w[/ //].include?(node.symbol) ? 1 : 0
      when Formula then division_extender_count(node.value)
      else 0
      end
    end

    # A group (Fenced/Sqrt) wrapping a bare separator — Fenced.new("(", ext) —
    # is as unrenderable as a dangling one; its value is never a lone Extender
    # in valid parser/compose output.
    def guard_container!(inner)
      raise Errors::MisplacedExtenderError if inner.is_a?(Extender)

      guard_renderable!(inner)
    end

    def reject_misplaced_extenders!(terms)
      misplaced = terms.first.is_a?(Extender) ||
        terms.last.is_a?(Extender) || adjacent_extenders?(terms)
      raise Errors::MisplacedExtenderError if misplaced
    end

    def adjacent_extenders?(terms)
      terms.each_cons(2).any? do |left, right|
        left.is_a?(Extender) && right.is_a?(Extender)
      end
    end

    def renderable_container?(node)
      node.is_a?(Formula) || node.is_a?(Fenced) || node.is_a?(Sqrt)
    end

    def extract_dimensions(formula)
      formula.each_with_object([]) do |term, dimensions|
        case term
        when Dimension
          dimensions << term
        when Sqrt
          if term.value.is_a?(Dimension)
            sqrt_term = term.value.dup
            sqrt_term.power_numerator = Number.new("0.5")
            dimensions << sqrt_term
          elsif term.value.is_a?(Fenced)
            dimensions.concat(Array(term.value.dimensions_extraction))
          end
        when Formula
          dimensions.concat(extract_dimensions(term.value))
        when Fenced
          dimensions.concat(Array(term.dimensions_extraction))
        end
      end
    end

    def extract_units(formula)
      formula.each_with_object([]) do |term, units_arr|
        case term
        when Unit
          units_arr << term.dup
        when Formula
          units_arr.concat(extract_units(term.value.dup))
        when Sqrt
          next unless term.value.is_a?(Unit)

          units_arr << term.value
        when Fenced
          units_arr.concat(extract_units([term.value]))
        end
      end
    end

    # The formula's unit leaves, public: the localization adapter and
    # consumers need the parsed units without the rendering pipeline.
    public :extract_units

    def units(options)
      all_units = extract_units(value)
      norm_text = all_units.map(&:xml_postprocess_name).join("*")
      dims = Utility.units2dimensions(extract_units(value))
      [
        Utility.unit(all_units, self, dims, norm_text,
                     options[:name] || explicit_value&.dig(:name), options),
        Utility.prefixes(all_units, options),
        *unique_dimensions(dims, norm_text),
        Utility.quantity(norm_text,
                         options[:quantity] || explicit_value&.dig(:quantity),
                         dims),
      ].join
    end

    def unique_dimensions(dims, norm_text)
      [
        Utility.dimension(norm_text),
        Utility.dimension_components(dims),
      ].uniq
    end

    def dimensions(dims, options)
      dim_id = dims.map(&:generate_id).join
      attributes = { id: "D_#{dim_id}" }
      dims.each { |dim| attributes.merge!(dim.xml_instances_hash(options)) }
      Model::Dimension.new(
        **attributes,
        lutaml_register: Configuration.lutaml_register_id,
      ).to_xml.force_encoding("UTF-8")
    end

    def sort_dims(values)
      dims_hash = Utility::DIM2D
      values.sort do |first, second|
        dims_hash.dig(first.dimension_name,
                      :order) <=> dims_hash.dig(second.dimension_name, :order)
      end
    end

    def prefixes(options)
      norm_text = @norm_text&.split("-")&.first
      prefix_object = Unit.new("", prefix: Prefix.new(norm_text))
      [
        Utility.prefixes([prefix_object], options),
        Utility.dimension(norm_text),
        Utility.quantity(norm_text,
                         options[:quantity] || explicit_value&.dig(:quantity)),
      ].join
    end

    def ensure_plurimath_defined!
      return if plurimath_available?

      require "plurimath"
    rescue LoadError
      raise Errors::PlurimathLoadError
    end

    def add_math_element(math_instance, child_hash)
      method_name = child_hash[:method_name]
      method_value = math_instance.public_send(:"#{method_name}_value") || []
      method_value += Array(child_hash[:value])
      math_instance.public_send(:"#{method_name}_value=", method_value)
      math_instance.element_order << mathml_order_marker(method_name)
    end

    def plurimath_available?
      Object.const_defined?(:Plurimath) &&
        Plurimath.const_defined?(:Math) &&
        Plurimath.const_defined?(:Mathml)
    end

    def process_value(math, mathml_instances)
      case mathml_instances
      when Array
        mathml_instances.each { |hash| process_value(math, hash) }
      when Hash
        add_math_element(math, mathml_instances)
      end
    end

    def update_options(options)
      # Validate render options on every path (a directly-rendered non-root
      # Formula would otherwise skip this and leak at the extender).
      Compose.validate_name!(options[:name])
      Compose.validate_multiplier!(options[:multiplier])
      quantity_value = options[:value] || explicit_value&.dig(:value)
      Compose.validate_value!(quantity_value)
      number_mult_sign = options[:number_mult_sign] ||
        explicit_value&.dig(:number_mult_sign)
      Compose.validate_number_mult_sign!(number_mult_sign)
      quantity_symbol = options[:quantity_symbol] ||
        explicit_value&.dig(:quantity_symbol)
      Compose.validate_quantity_symbol!(quantity_symbol)
      return options unless root

      multiplier = options[:multiplier] || explicit_value&.dig(:multiplier)
      explicit_parenthesis = options.key?(:explicit_parenthesis) ? options[:explicit_parenthesis] : true
      options.merge(multiplier: multiplier,
                    explicit_parenthesis: explicit_parenthesis,
                    value: quantity_value,
                    number_mult_sign: number_mult_sign,
                    quantity_symbol: quantity_symbol).compact
    end

    # The quantity's numerical value for this render (the value: input
    # option), or nil when the formula renders its unit alone.
    # The root render: one <math> carrying every term, with the quantity's
    # numerical value leading per the spacing law.
    def root_mathml(options)
      math = mml_v4_new(:math, display: "block")
      math.ordered = true
      math.element_order ||= []
      mathml_instances(options).each { |rendered| process_value(math, rendered) }
      xml = if fast_nodes?
              MathmlSerializer.serialize(math)
            else
              math.to_xml(register: mml_v4_register_id)
            end
      xml.gsub(%r{&amp;(.*?)(?=</)}, '&\1')
        .force_encoding("UTF-8")
    end

    # The composed render: each term's MathML element, the quantity value
    # leading per the spacing law.
    def composed_mathml(options)
      mathml_instances(options)
    end

    # Every term's MathML element list, with the quantity value leading per
    # the spacing law and, for the quantity-calculus forms, the quantity
    # symbol heading or equating the quantity.
    def mathml_instances(options)
      instances = value.map { |obj| obj.to_mathml(options) }
      return instances if instances.empty?

      instances[0] = quantity_mathml_prefix(instances[0], options)
      leading, trailing = mathml_quantity_calculus(options)
      if leading.any?
        first = instances[0].is_a?(Array) ? instances[0] : [instances[0]]
        instances[0] = leading + first
      end
      instances << trailing if trailing.any?
      instances
    end

    # SI Brochure (9th ed.) 5.4.1 — quantity calculus: Q = {Q}[Q] when a
    # value is given, the ratio heading Q/unit when it is not (a compound
    # unit is bracketed: v^2/(m/s^2)). The quantity symbol is an mi (italic
    # by default); the unit stays upright.
    def mathml_quantity_calculus(options)
      return [[], []] unless root

      symbol = quantity_symbol(options)
      return [[], []] if symbol.nil?

      symbol_element = { method_name: :mi,
                         value: mml_v4_new(:mi, value: symbol) }
      if quantity_value(options)
        return [[symbol_element, mo_element("=")], []]
      end

      leading = [symbol_element, mo_element("/")]
      return [leading, []] unless compound_unit?

      [leading + [mo_element("(")], [mo_element(")")]]
    end

    def mo_element(text)
      { method_name: :mo, value: mml_v4_new(:mo, value: text) }
    end

    def quantity_value(options)
      QuantityValue.coerce(options[:value] || explicit_value&.dig(:value))
    end

    # The quantity's symbol (e.g. "p", "v", "λ") for the quantity-calculus
    # forms, or nil when the unit renders alone.
    def quantity_symbol(options)
      symbol = options[:quantity_symbol] ||
        explicit_value&.dig(:quantity_symbol)
      symbol&.to_s
    end

    # Every unit the formula renders, through nested groups and composed
    # sub-formulas.
    def rendered_units(node = value, found = [])
      if node.is_a?(Array)
        node.each { |term| rendered_units(term, found) }
      elsif node.is_a?(Unit)
        found << node
      elsif renderable_container?(node) || node.is_a?(Formula)
        rendered_units(node.value, found)
      end
      found
    end

    # The no-space exception applies only when the formula is solely
    # plane-angle units; anything else (degree Celsius included) takes the
    # space.
    def plane_angle_only?
      units = rendered_units
      !units.empty? && units.all? { |unit| PLANE_ANGLE_UNIT_IDS.include?(unit.unit_name) }
    end

    # Flat-text writers: the unit string, with the quantity value leading per
    # the spacing law, or the quantity-calculus form (Q = {Q}[Q] with a
    # value, Q/unit without one). Only the root formula renders the value
    # and the quantity symbol.
    def flat_render(writer, separator, options)
      unit = value.map { |obj| obj.public_send(writer, update_options(options)) }.join
      return unit unless root

      symbol = quantity_symbol(options)
      return with_quantity_prefix(unit, separator, options, writer) if symbol.nil?
      return quantity_equation(symbol, unit, separator, options, writer) if quantity_value(options)

      quantity_heading(symbol, unit, writer)
    end

    # Q = {Q}[Q]: the quantity symbol, an equals sign, then the value and
    # the unit per the spacing law.
    def quantity_equation(symbol, unit, separator, options, writer)
      "#{symbol_text(symbol, writer)} = " \
        "#{with_quantity_prefix(unit, separator, options, writer)}"
    end

    # Q/unit for a table heading or graph axis: the entries are plain
    # numbers. A compound unit in the denominator takes brackets (SI
    # Brochure 5.4.1 writes v^2/(m/s^2)).
    def quantity_heading(symbol, unit, writer)
      denominator = compound_unit? ? "(#{unit})" : unit
      "#{symbol_text(symbol, writer)}/#{denominator}"
    end

    def symbol_text(symbol, writer)
      writer == :to_html ? "<i>#{symbol}</i>" : symbol
    end

    def compound_unit?
      value.size > 1 || value.any? do |term|
        term.is_a?(Formula) || term.is_a?(Fenced) || term.is_a?(Sqrt)
      end
    end

    # Flat-text writers: the value, then the law's separator, then the unit
    # string. Only the root formula renders the quantity's value.
    def with_quantity_prefix(rendered, separator, options, writer = :to_unicode)
      quantity = quantity_value(options)
      return rendered if quantity.nil? || !root

      separator = "" if plane_angle_only?
      "#{quantity.public_send(writer)}#{separator}#{rendered}"
    end

    # MathML writers: the value's elements, then a thickmathspace gap to the
    # unit (none for the plane-angle units). Returns the process_value
    # element list: the value's elements, the gap, then the unit's own.
    def quantity_mathml_prefix(rendered, options)
      quantity = quantity_value(options)
      return rendered if quantity.nil? || !root

      elements = quantity.mathml_elements
      unless plane_angle_only?
        elements << { method_name: :mspace,
                      value: mml_v4_from_xml(:mspace, '<mspace width="thickmathspace"/>') }
      end
      elements << rendered
      elements
    end

    def compact_mathml_for_plurimath(mathml)
      mathml.gsub(/>\s+</, "><").strip
    end
  end
end
