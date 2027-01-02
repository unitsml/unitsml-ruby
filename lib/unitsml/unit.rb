# frozen_string_literal: true

module Unitsml
  class Unit
    include MathmlHelper
    include Compose::Composable
    include PowerNumerator
    include ContextAware

    attr_accessor :unit_name, :prefix

    SI_UNIT_SYSTEM = %w[si_base si_derived_special
                        si_derived_non_special].freeze

    # context: the Context this unit resolves against; the current one when
    # omitted. Every later lookup (symbols, names, system, rendering) runs in
    # that Context, whatever Context is current by then.
    def initialize(unit_name,
                   power_numerator = nil,
                   prefix: nil,
                   context: nil)
      own_context(context)
      within_own_context do
        @prefix = coerce_prefix(prefix)
        @unit_name = resolve_ref(unit_name)
        validate_prefix_attachment!
        self.power_numerator = power_numerator
      end
    end

    def ==(other)
      self.class == other.class &&
        prefix == other&.prefix &&
        unit_name == other&.unit_name &&
        power_numerator == other&.power_numerator
    end

    # The UnitsDB record of this unit, resolved in the owning Context: a unit
    # parsed under an explicit Context keeps reading that Context's database
    # after the block that scoped the parse (unitsml-ruby#166).
    def unit_instance
      within_own_context do
        Unitsdb.units.find_by_name(unit_name)
      end
    end

    def unknown_name?
      unit_name == Utility::UNKNOWN
    end

    def unit_symbols
      unit_instance.symbols.find { |symbol| symbol.id == unit_name }
    end

    def to_mathml(options = {})
      tag_name, value = unit_mathml_model
      if prefix
        value = mml_v4_with_content(
          value,
          "#{prefix.to_mathml(options.merge(parent: value))}#{Array(value.value).join}",
        )
      end
      if power_numerator
        value = msup_tag(
          { method_name: tag_name, value: value },
          options,
        )
        tag_name = :msup
      end
      { method_name: tag_name.to_sym, value: value }
    end

    def to_latex(options = {})
      value = unit_symbols&.latex
      value = "#{value}^#{power_numerator.to_latex(options)}" if power_numerator
      value = "#{prefix.to_latex(options)}#{value}" if prefix
      value
    end

    def to_asciimath(options = {})
      value = unit_symbols&.ascii
      value = "#{value}^#{power_numerator.to_asciimath(options)}" if power_numerator
      value = "#{prefix.to_asciimath(options)}#{value}" if prefix
      value
    end

    def to_html(options = {})
      value = unit_symbols&.html
      value = "#{value}<sup>#{power_numerator.to_html(options)}</sup>" if power_numerator
      value = "#{prefix.to_html(options)}#{value}" if prefix
      value
    end

    def to_unicode(options = {})
      value = unit_symbols&.unicode
      value = "#{value}^#{power_numerator.to_unicode(options)}" if power_numerator
      value = "#{prefix.to_unicode(options)}#{value}" if prefix
      value
    end

    def enumerated_name
      unit_instance.names.find { |name| name.lang == "en" }&.value
    end

    def prefix_name
      prefix&.prefix_name
    end

    def system_type
      system_reference&.first&.id
    end

    def si_derived_bases
      unit_instance.si_derived_bases
    end

    def xml_postprocess_name
      "#{prefix_name}#{unit_name}#{display_exp}"
    end

    def si_system_type?
      SI_UNIT_SYSTEM.include?(downcase_system_type)
    end

    def downcase_system_type
      Utility.snake_case(system_type)
    end

    private

    # Resolve a unit reference to a canonical symbol id, exactly like the parser
    # (symbol ids win; complete UnitsDB short names use their first symbol).
    # The empty string and UNKNOWN sentinel pass through untouched (internal
    # callers rely on them); nil fails fast rather than silently building
    # a broken unit. Raises for anything unresolvable.
    def resolve_ref(ref)
      raise Errors::UnknownUnitError.new(value: ref) if Compose.type?(NilClass, ref)

      string = Compose.safe_string(ref)
      raise Errors::UnknownUnitError.new(value: ref) if string.nil?
      return string if string.empty? || string == Utility::UNKNOWN

      symbol_id = resolve_symbol_id(string)
      return symbol_id if symbol_id

      raise Errors::UnknownUnitError.new(value: ref)
    end

    # Some UnitsDB symbols contain sibling MathML elements (for example m/s).
    # Give those fragments one root without adding a row to single-root symbols.
    def unit_mathml
      within_own_context do
        RactorXml.guard!("Unitsml::Unit#unit_mathml")
        Unitsdb.units.unit_mathml(unit_name)
      end
    end

    # Parsed MML model for this unit symbol, reused across renders of the same
    # unit. Keyed by unit_name so mutating the attribute invalidates it. The
    # fast-node tree used inside Formula rendering has its own slot so a
    # public node render (expecting an Mml::V4 object) never sees one.
    def unit_mathml_model
      if fast_nodes?
        return @unit_mathml_fast_model if @unit_mathml_fast_model_name == unit_name
      elsif @unit_mathml_model_name == unit_name
        return @unit_mathml_model
      end

      value = unit_mathml
      tag_name = value.match(/^<(?<tag>\w+)/)[:tag]
      model = [tag_name, mml_v4_from_xml(tag_name, value)]
      if fast_nodes?
        @unit_mathml_fast_model = model
        @unit_mathml_fast_model_name = unit_name
      else
        @unit_mathml_model = model
        @unit_mathml_model_name = unit_name
      end
      model
    end

    def resolve_symbol_id(string)
      return string if Unitsdb.units.find_by_symbol_id(string)

      unit = Unitsdb.units.find_by_short(string)
      symbols = unit&.symbols
      symbols&.first&.id
    end

    # A pre-built Prefix (the parse path) is passed through untouched, so the
    # parser keeps its lazy resolution. A string/symbol prefix (the builder) is
    # validated eagerly and wrapped.
    def coerce_prefix(prefix)
      return prefix if Compose.type?(NilClass, prefix)
      return validate_prefix_object(prefix) if Compose.type?(Prefix, prefix)

      coerce_prefix_string(prefix)
    end

    def coerce_prefix_string(prefix)
      name = Compose.safe_string(prefix)
      raise Errors::UnknownPrefixError.new(value: prefix) if name.nil?

      # A blank prefix means "no prefix", and the UNKNOWN sentinel from internal
      # decomposition (combine_prefixes for da-/h-prefixed derived units, whose
      # unit is dropped before rendering) both resolve to nil rather than an
      # unvalidated bare string that would crash at render time.
      return if name.strip.empty? || name == Utility::UNKNOWN
      unless Unitsdb.prefixes.find_by_symbol_name(name)
        raise Errors::UnknownPrefixError.new(value: prefix)
      end

      Prefix.new(name)
    end

    # A pre-built Prefix (the parse path) is kept as-is so the parser retains
    # its lazy resolution; a directly-constructed one carrying an unresolvable
    # name is rejected here rather than crashing at render.
    def validate_prefix_object(prefix)
      name = Compose.safe_string(prefix.prefix_name)
      raise Errors::UnknownPrefixError.new(value: prefix) if name.nil?
      return prefix if name.strip.empty? || name == Utility::UNKNOWN
      return prefix if Unitsdb.prefixes.find_by_symbol_name(name)

      raise Errors::UnknownPrefixError.new(value: prefix)
    end

    # The SI Brochure's prefix rules (5.2, 5.4.7): a prefix is part of the
    # unit symbol it precedes, compound prefixes are never used, and a prefix
    # never attaches to the symbol 1. A symbol that is itself a prefixed
    # symbol (kg, dB, mbar, ...) therefore takes no further prefix — a prefix
    # attaches to the base unit symbol (gram, bel), never to a prefixed one
    # (microkilogram is spelled ug, never ukg). The parser's token tables
    # already enforce this; direct construction (Unit.new, Unitsml.compose,
    # the fluent chain) reaches here and is refused the same way.
    def validate_prefix_attachment!
      name = attached_prefix_name
      return if name.nil?
      return if unit_name.nil? || unit_name.empty? || unit_name == Utility::UNKNOWN

      raise unity_prefix_error(name) if unit_name == "1"
      raise abbreviation_prefix_error(name) if forbidden_abbreviation?(name)

      return unless Unitsdb.units.find_by_name(unit_name)&.prefixed

      raise Errors::PrefixAttachmentError.new(prefix: name, unit: unit_name,
                                              reason: :compound)
    end

    # The prefix's symbol name, or nil when the unit carries no prefix (the
    # UNKNOWN sentinel from internal decomposition means "no prefix" too).
    def attached_prefix_name
      name = Compose.safe_string(prefix&.prefix_name)
      return if name.nil? || name.empty? || name == Utility::UNKNOWN

      name
    end

    def unity_prefix_error(name)
      Errors::PrefixAttachmentError.new(prefix: name, unit: unit_name,
                                        reason: :unity)
    end

    # SI Brochure 5.2: "It is not permissible to use abbreviations for unit
    # symbols or unit names, such as sec (for either s or second), sq. mm
    # (for either mm2 or square millimetre), cc (for either cm3 or cubic
    # centimetre), or mps (for either m/s or metre per second)." The token
    # tables refuse all but "cc", which the prefix c on the symbol c (the
    # natural unit of velocity) would spell: a prefix combination that
    # spells one of the listed abbreviations is refused. Other legal
    # symbol compositions (the pinned legacy kstatampere, r-e) stay valid.
    FORBIDDEN_ABBREVIATIONS = %w[sec sq cc mps].freeze

    def forbidden_abbreviation?(prefix_name)
      FORBIDDEN_ABBREVIATIONS.include?("#{prefix_name}#{unit_name}")
    end

    def abbreviation_prefix_error(name)
      Errors::PrefixAttachmentError.new(prefix: name, unit: unit_name,
                                        reason: :abbreviation)
    end

    def display_exp
      return unless power_numerator

      exp = power_numerator.raw_value
      "^#{exp}" if exp != "1"
    end

    def system_reference
      unit_instance.unit_system_reference
    end

    def msup_tag(value, options)
      msup = mml_v4_new(:msup)
      msup.ordered = true
      msup.element_order = []
      [value, power_numerator.to_mathml(options)].flatten.each do |record|
        values = msup.public_send("#{record[:method_name]}_value") || []
        values += [record[:value]]
        msup.element_order << mathml_order_marker(record[:method_name])
        msup.public_send("#{record[:method_name]}_value=", values)
      end
      msup
    end
  end
end
