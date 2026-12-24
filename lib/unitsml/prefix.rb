# frozen_string_literal: true

module Unitsml
  class Prefix
    include MathmlHelper
    include ContextAware

    attr_accessor :prefix_name, :only_instance

    # context: the Context this prefix resolves against; the current one when
    # omitted (see Unitsml::ContextAware).
    def initialize(prefix_name, only_instance = false, context: nil)
      own_context(context)
      @prefix_name = prefix_name
      @only_instance = only_instance
    end

    def ==(other)
      self.class == other.class &&
        prefix_name == other&.prefix_name &&
        only_instance == other&.only_instance
    end

    # The UnitsDB record of this prefix, resolved in the owning Context.
    def prefix_instance
      within_own_context do
        @prefix_instance ||= Unitsdb.prefixes.find_by_symbol_name(prefix_name)
      end
    end

    def id
      @id ||= prefix_instance.identifiers.find do |prefix|
        prefix.type == "nist"
      end&.id
    end

    def name
      @name ||= prefix_instance.names.find { |name| name.lang == "en" }.value
    end

    def prefix_symbols
      prefix_instance.symbols.last
    end

    def to_mathml(_options = {})
      symbol = Utility.string_to_html_entity(
        Utility.html_entity_to_unicode(
          prefix_symbols.html,
        ),
      )
      return symbol unless only_instance

      { method_name: :mi, value: mml_v4_new(:mi, value: symbol) }
    end

    def to_latex(_options = {})
      prefix_symbols.latex
    end

    def to_asciimath(_options = {})
      prefix_symbols.ascii
    end

    def to_html(_options = {})
      prefix_symbols.html
    end

    def to_unicode(_options = {})
      prefix_symbols.unicode
    end

    def symbolid
      prefix_symbols&.ascii
    end

    def base
      prefix_instance.base
    end

    def power
      prefix_instance.power
    end
  end
end
