# frozen_string_literal: true

require "asciiunits"

# Older asciiunits releases leave the artifact path constants unfrozen;
# worker Ractors cannot read non-shareable constants, so freeze them once in
# the main Ractor.
if defined?(Ractor) && Ractor.respond_to?(:make_shareable)
  %i[
    ARTIFACT_PATH TABLES_DIR GRAMMAR_PATH CORPUS_PATH MODEL_PATH REPO_ROOT
  ].each do |name|
    value = Asciiunits.const_get(name)
    Ractor.make_shareable(value) unless Ractor.shareable?(value)
  end
end

module Unitsml
  # Parses AsciiUnits expressions through the asciiunits PARG artifact
  # (github.com/unitsml/asciiunits) into the Formula object model.
  class Parser
    attr_accessor :text

    def initialize(text)
      @regexp = /(quantity_symbol|number_mult_sign|quantity|name|symbol|multiplier|value):\s*/
      @text = extract_equation(text)
      @orig_text = @text
      @text = @text.gsub("−", "-")
      post_extras
    end

    # A token the grammar accepts can still violate a unit-symbol rule the
    # token tables cannot express (a prefix on an italic symbol spells the
    # forbidden abbreviation "cc"): the tree mapper's Unit rejects it with a
    # typed PrefixAttachmentError, which is a parse failure like any other.
    def parse
      tree = parse_tree
      mapped = Parg::TreeMapper.new.apply(tree)
      formula = build_formula(mapped)
      update_units_exponents(formula.value, false)
      formula.value = expand_compound_powers(formula.value)
      formula.value.first.only_instance = true if text.end_with?("-")
      formula
    rescue Errors::PrefixAttachmentError
      raise Errors::ParseError.new(text)
    end

    class << self
      # The artifact of the current thread's Context (shared by the Fibers of
      # that thread, never across Ractors).
      def artifact
        Context.current.artifact
      end

      def load_artifact
        require "asciiunits"
        check_artifact_version
        Asciiunits.load_artifact
      rescue LoadError => e
        raise Errors::PargLoadError.new("the asciiunits gem", e.message)
      end

      private

      def check_artifact_version
        return if version_at_least?(Asciiunits::VERSION, "0.1.8")

        raise Errors::PargLoadError.new(
          "the asciiunits gem",
          "complete short-name tokens require asciiunits >= 0.1.8; " \
          "loaded #{Asciiunits::VERSION}",
        )
      end

      # Avoid Gem::Version, whose class variables are not accessible from
      # non-main Ractors.
      def version_at_least?(actual, required)
        actual_parts = actual.to_s.split(".").map(&:to_i)
        required_parts = required.to_s.split(".").map(&:to_i)
        [actual_parts.length, required_parts.length].max.times do |index|
          left = actual_parts[index] || 0
          right = required_parts[index] || 0
          return true if left > right
          return false if left < right
        end
        true
      end
    end

    # The artifact is loaded first, so Parsanol is defined by the time the
    # rescue clause names it.
    #
    # Worker Ractors parse with the pure-Ruby engine: the native/FFI engine's
    # handles and buffers are process-level state. The pure-Ruby engine is
    # slower (~16x; see scripts/benchmark_ractor_parser.rb and the "Ractor
    # support" section of docs/README.adoc); revisit when the native engine
    # becomes Ractor-safe.
    def parse_tree
      artifact = self.class.artifact
      mode = RactorSupport.worker_ractor? ? :ruby : :native
      begin
        artifact.parse("expression", text, mode: mode)
      rescue ::Parsanol::ParseFailed
        raise Errors::ParseError.new(text)
      end
    end

    def update_units_exponents(array, inverse, sqrt = false)
      array.each do |object|
        if object.is_a?(Sqrt)
          object = object.value
          if object.is_a?(Unit)
            object.power_numerator = Number.new("0.5")
          else
            update_units_exponents([object], inverse, true)
          end
        end

        inverse = update_term_exponent(object, inverse, sqrt)
      end
    end

    # Apply the sqrt/inverse state to one term; returns the inverse state for
    # the next term (a "/" or "//" separator flips it).
    def update_term_exponent(object, inverse, sqrt)
      case object
      when Unit, Dimension then update_leaf_exponent(object, inverse, sqrt)
      when Extender then return !inverse if ["/", "//"].any?(object.symbol)
      when Formula then update_units_exponents(object.value, inverse)
      when Fenced then update_units_exponents([object.value], inverse, sqrt)
      end
      inverse
    end

    # Units and dimensions follow the same rule: a sqrt sets the 0.5 exponent,
    # otherwise a term after "/" has its exponent inverted.
    def update_leaf_exponent(object, inverse, sqrt)
      return object.power_numerator = Number.new("0.5") if sqrt

      object.inverse_power_numerator if inverse
    end

    def post_extras
      return nil unless @regexp.match?(text)

      @extras_hash = {}
      texts_array = text&.split(",")&.map(&:strip)
      @text = texts_array&.shift
      texts_array&.map { |text| parse_extras(text) }
    end

    def parse_extras(text)
      return nil unless @regexp.match?(text)

      key, _, value = text&.partition(":")
      @extras_hash[key&.to_sym] ||= value&.strip
    end

    private

    # A named compound is one token, so its exponent belongs to every
    # factor. Expand its symbol expression before rendering or dimensions
    # are calculated, retaining the caller's original expression text.
    def expand_compound_powers(node)
      case node
      when Array then node.map { |child| expand_compound_powers(child) }
      when Unit then expand_unit_power(node)
      when Formula
        node.value = expand_compound_powers(node.value)
        node
      when Sqrt
        original = node.value
        node.value = expand_compound_powers(original)
        original.is_a?(Unit) && node.value.is_a?(Formula) ? node.value : node
      when Fenced
        Fenced.new(node.open_paren, expand_compound_powers(node.value), node.close_paren)
      else node
      end
    end

    def expand_unit_power(node)
      return node unless node.power_numerator && node.unit_name.match?(%r{[*/^]})

      formula = self.class.new(node.unit_name).parse
      formula.root = false
      factor = Rational(node.power_numerator.raw_value.gsub("//", "/"))
      scale_compound_powers(formula.value, factor)
      formula
    rescue Errors::ParseError
      raise Errors::ParseError.new(text)
    end

    def scale_compound_powers(node, factor)
      case node
      when Array then node.each { |child| scale_compound_powers(child, factor) }
      when Unit, Dimension
        exponent = node.power_numerator ? Rational(node.power_numerator.raw_value.gsub("//", "/")) : 1
        node.power_numerator = Number.new(Compose.numeric_exponent_string(exponent * factor))
      when Extender
        node.symbol = "*" if ["/", "//"].include?(node.symbol)
      when Formula, Fenced, Sqrt then scale_compound_powers(node.value, factor)
      end
    end

    def build_formula(mapped)
      formula_value = mapped.is_a?(Formula) ? mapped.value : [mapped].flatten
      Formula.new(
        formula_value,
        explicit_value: @extras_hash,
        root: true,
        orig_text: @orig_text,
        norm_text: text,
      )
    end

    def extract_equation(text)
      return text unless text&.start_with?("unitsml(")

      text.delete_prefix("unitsml(").delete_suffix(")")
    end
  end
end
