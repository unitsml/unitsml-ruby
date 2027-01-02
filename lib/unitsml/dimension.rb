# frozen_string_literal: true

module Unitsml
  class Dimension
    include MathmlHelper
    include Compose::Composable
    include PowerNumerator
    include ContextAware

    attr_accessor :dimension_name

    # context: the Context this dimension resolves against; the current one
    # when omitted (see Unitsml::ContextAware).
    def initialize(dimension_name, power_numerator = nil, context: nil)
      own_context(context)
      within_own_context do
        @dimension_name = safe_dimension_name(dimension_name)
        self.power_numerator = power_numerator
      end
    end

    def ==(other)
      self.class == other.class &&
        dimension_name == other&.dimension_name &&
        power_numerator == other&.power_numerator
    end

    # The UnitsDB record of this dimension, resolved in the owning Context.
    def dim_instance
      within_own_context do
        @dim_instance ||=
          Unitsdb.dimensions.find_parsables_by_id(dimension_name)
      end
    end

    def dim_symbols
      dim_instance.public_send(dim_instance.processed_keys.last).symbols.first
    end

    def to_mathml(options = {})
      # MathML key's value in unitsdb/dimensions.yaml
      # file includes mi tags only.
      value = mml_v4_from_xml(:mi, dim_symbols.mathml)
      method_name = if power_numerator
                      value = msup_tag(value, options)
                      :msup
                    else
                      :mi
                    end
      { method_name: method_name, value: value }
    end

    def to_latex(options = {})
      power_numerator_generic_code(:latex, options)
    end

    def to_asciimath(options = {})
      power_numerator_generic_code(:ascii, options)
    end

    def to_unicode(options = {})
      power_numerator_generic_code(:unicode, options)
    end

    def to_html(options = {})
      value = dim_symbols.html
      value = "#{value}#{html_numerator_conversion(options)}" if power_numerator
      value
    end

    def generate_id
      "#{dimension_name.split('_').last}#{power_numerator&.raw_value}"
    end

    def to_xml(_options = {})
      within_own_context do
        attributes = {
          symbol: dim_instance.processed_symbol,
          power_numerator: power_numerator&.raw_value || 1,
        }
        Model::DimensionQuantities.const_get(modelize(element_name)).new(
          **attributes,
          lutaml_register: Configuration.lutaml_register_id,
        )
      end
    end

    def xml_instances_hash(options)
      { element_name => to_xml(options) }
    end

    def xml_component
      {
        dimension: modelize(element_name),
        symbol: dim_instance.processed_symbol,
        power: power_numerator&.raw_value || 1,
      }
    end

    def modelize(value)
      value&.split("_")&.map(&:capitalize)&.join
    end

    # Parser-style source text for the dimension, e.g. "dim_L" or "dim_L^2".
    # Mirrors Unit#xml_postprocess_name so composed text is built the same way.
    def xml_postprocess_name
      "#{dimension_name}#{display_exp}"
    end

    private

    # Resolve a dimension reference to a known parsable id, as Unit#resolve_ref
    # does for units: a pathological name (BasicObject / bad #to_s) or an
    # unresolvable one fails fast as UnknownDimensionError instead of crashing
    # at render on a nil dim_instance. The parser only ever supplies ids the
    # grammar produced, so valid names pass through unchanged.
    def safe_dimension_name(name)
      string = Compose.safe_string(name)
      return string if string && Unitsdb.dimensions.parsables.key?(string)

      raise Errors::UnknownDimensionError.new(value: name)
    end

    def display_exp
      return unless power_numerator

      exp = power_numerator.raw_value
      "^#{exp}" if exp != "1"
    end

    def html_numerator_conversion(options)
      "<sup>#{power_numerator.to_html(options)}</sup>"
    end

    def power_numerator_generic_code(method_name, options)
      value = dim_symbols.public_send(method_name)
      return value unless power_numerator

      method_name = :asciimath if method_name == :ascii
      "#{value}^#{power_numerator&.public_send(:"to_#{method_name}", options)}"
    end

    def element_name
      dim_instance.processed_keys.first
    end

    def msup_tag(value, options)
      mathml = power_numerator.to_mathml(options)
      msup = mml_v4_new(
        :msup,
        mrow_value: [mml_v4_new(:mrow, mi_value: [value])],
      )
      [mathml].flatten.each do |record|
        record_values = msup.public_send("#{record[:method_name]}_value") || []
        record_values += [record[:value]]
        msup.public_send("#{record[:method_name]}_value=", record_values)
      end
      msup
    end
  end
end
