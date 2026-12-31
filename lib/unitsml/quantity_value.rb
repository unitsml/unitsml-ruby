# frozen_string_literal: true

module Unitsml
  # A quantity's numerical value as it is rendered before the unit
  # (plurimath#644). Two forms exist:
  #
  # * plain — a digit string (a String or Numeric), rendered verbatim in
  #   every writer (the slice-1 form, unchanged); or
  # * scientific — a mantissa, an optional concise uncertainty in
  #   parentheses, and a power-of-ten exponent. SI Brochure (9th ed.) 5.4.5:
  #   "m_n = 1.674 927 471 21(21) × 10^-27 kg, where ... the number in
  #   parentheses is the numerical value of the standard uncertainty of the
  #   estimated value of m_n referred to the last digits of the quoted value;
  #   in this case u(m_n) = 0.000 000 021 × 10^-27 kg."
  #
  # The multiplication sign between the mantissa and the power of ten is the
  # multiplication sign ×: SI Brochure 5.4.6 allows only × (or brackets) for
  # values of quantities, never the half-high dot, and only × for numbers.
  # rhoella carries the same constraint as number_mult_sign: "×".
  class QuantityValue
    include MathmlHelper

    MULTIPLICATION_SIGN = "×"
    SCIENTIFIC = /\A(?<mantissa>[+-]?[0-9]+(?:[.,][0-9]+)?)
                   (?:\((?<uncertainty>[0-9]+)\))?
                   [eE](?<exponent>[+-]?[0-9]+)\z/x
    EXPONENT = /\A[+-]?[0-9]+\z/
    DIGITS = /\A[0-9]+\z/
    KEYS = %i[mantissa exponent uncertainty].freeze

    attr_reader :mantissa, :exponent, :uncertainty

    # A plain verbatim value, or a scientific value. Given as a Hash
    # (mantissa:, exponent:, uncertainty:), a QuantityValue, a String (a
    # scientific literal "<mantissa>[(<digits>)]e<exponent>" becomes a
    # scientific value, anything else stays verbatim) or a Numeric. nil
    # stays nil (no value).
    def self.coerce(value)
      case value
      when NilClass then nil
      when QuantityValue then value
      when Hash then from_hash(value)
      when String then from_string(value)
      when Numeric then new(plain: value.to_s)
      else raise Errors::InvalidUnitEntryError.new(value: value, field: :value)
      end
    end

    # The compose/render boundary check: coerce, so a malformed value fails
    # before any writer runs.
    def self.validate!(value)
      coerce(value)
      nil
    end

    def self.from_string(string)
      match = SCIENTIFIC.match(string)
      return new(plain: string) unless match

      new(mantissa: match[:mantissa], exponent: match[:exponent],
          uncertainty: match[:uncertainty])
    end

    def self.from_hash(hash)
      symbolized = hash.to_h { |key, value| [key.to_s.to_sym, value] }
      unless (symbolized.keys - KEYS).empty?
        raise Errors::InvalidUnitEntryError.new(value: hash, field: :value)
      end

      new(**symbolized.slice(*KEYS))
    end

    def initialize(plain: nil, mantissa: nil, exponent: nil, uncertainty: nil)
      if plain
        @plain = plain
        return
      end

      @plain = nil
      @mantissa = validate_mantissa(mantissa)
      @exponent = validate_exponent(exponent)
      @uncertainty = validate_uncertainty(uncertainty)
    end

    def plain?
      !@plain.nil?
    end

    def scientific?
      !plain? && !exponent.nil?
    end

    # The standard uncertainty the concise digits denote (SI Brochure 5.4.5):
    # the digits sit at the mantissa's last decimal places, under the same
    # power of ten — 1.67492747121(21)e-27 folds to 0.000000021 × 10^-27.
    def uncertainty_value
      return unless uncertainty

      self.class.new(mantissa: folded_uncertainty, exponent: exponent)
    end

    def to_asciimath
      return @plain if plain?
      return coefficient unless scientific?

      "#{coefficient} #{MULTIPLICATION_SIGN} 10^#{exponent}"
    end
    alias to_unicode to_asciimath

    def to_latex
      return @plain if plain?
      return coefficient unless scientific?

      "#{coefficient} \\times 10^{#{exponent}}"
    end

    def to_html
      return @plain if plain?
      return coefficient unless scientific?

      "#{coefficient} &#xd7; 10<sup>#{html_exponent}</sup>"
    end

    # The MathML elements of the value, in order: the mantissa, the concise
    # uncertainty's parentheses, the multiplication sign and the power of ten.
    def mathml_elements
      return [{ method_name: :mn,
                value: mml_v4_from_xml(:mn, "<mn>#{@plain}</mn>") }] if plain?

      elements = [{ method_name: :mn, value: mml_v4_new(:mn, value: mantissa) }]
      elements.concat(uncertainty_elements)
      return elements unless scientific?

      elements << { method_name: :mo, value: mml_v4_new(:mo, value: "&#xd7;") }
      elements << { method_name: :msup, value: exponent_msup }
      elements
    end

    private

    def validate_mantissa(mantissa)
      string = if Compose.type?(String, mantissa)
                 mantissa
               elsif Compose.type?(Numeric, mantissa)
                 mantissa.to_s
               end
      return string if string && !string.strip.empty?

      raise Errors::InvalidUnitEntryError.new(value: mantissa, field: :value)
    end

    def validate_exponent(exponent)
      return if exponent.nil?

      string = if Compose.type?(Integer, exponent) ||
                  Compose.type?(String, exponent)
                 exponent.to_s
               end
      if string.nil? || !EXPONENT.match?(string)
        raise Errors::InvalidUnitEntryError.new(value: exponent, field: :value)
      end

      Integer(string, 10).to_s
    end

    def validate_uncertainty(uncertainty)
      return if uncertainty.nil?
      return uncertainty if Compose.type?(String, uncertainty) &&
                            DIGITS.match?(uncertainty)

      raise Errors::InvalidUnitEntryError.new(value: uncertainty, field: :value)
    end

    def coefficient
      uncertainty ? "#{mantissa}(#{uncertainty})" : mantissa
    end

    def uncertainty_elements
      return [] unless uncertainty

      [{ method_name: :mo, value: mml_v4_new(:mo, value: "(") },
       { method_name: :mn, value: mml_v4_new(:mn, value: uncertainty) },
       { method_name: :mo, value: mml_v4_new(:mo, value: ")") }]
    end

    # <msup><mn>10</mn> exponent</msup>; a negative exponent is the minus
    # sign in an mrow, as Number#to_mathml writes any negative number.
    def exponent_msup
      base = { method_name: :mn, value: mml_v4_new(:mn, value: "10") }
      exponent_node = if exponent.start_with?("-")
                        { method_name: :mrow,
                          value: negative_exponent_row }
                      else
                        { method_name: :mn,
                          value: mml_v4_new(:mn, value: exponent) }
                      end
      msup_from(base, exponent_node)
    end

    def negative_exponent_row
      mml_v4_new(
        :mrow,
        mo_value: [mml_v4_new(:mo, value: "&#x2212;")],
        mn_value: [mml_v4_new(:mn, value: exponent.delete_prefix("-"))],
      )
    end

    def msup_from(base, exponent)
      msup = mml_v4_new(:msup)
      msup.ordered = true
      msup.element_order = []
      [base, exponent].each do |record|
        values = msup.public_send("#{record[:method_name]}_value") || []
        values += [record[:value]]
        msup.element_order << Lutaml::Xml::Element.new("Element",
                                                       record[:method_name].to_s)
        msup.public_send("#{record[:method_name]}_value=", values)
      end
      msup
    end

    def html_exponent
      sign = exponent.start_with?("-") ? "&#x2212;" : ""
      "#{sign}#{exponent.delete_prefix('-')}"
    end

    # The concise uncertainty digits at the mantissa's last decimal places.
    def folded_uncertainty
      digits = uncertainty.sub(/\A0+(?=[0-9])/, "")
      return "0" if digits.to_i.zero?

      places = decimal_places
      return digits if places.zero?

      marker = decimal_marker
      if digits.length > places
        cut = digits.length - places
        "#{digits[0...cut]}#{marker}#{digits[cut..]}"
      else
        "0#{marker}#{'0' * (places - digits.length)}#{digits}"
      end
    end

    def decimal_places
      marker = mantissa.rindex(/[.,]/)
      return 0 unless marker

      mantissa[(marker + 1)..].gsub(/[^0-9]/, "").length
    end

    def decimal_marker
      mantissa.rindex(",") ? "," : "."
    end
  end
end
