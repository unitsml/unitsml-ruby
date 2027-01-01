# frozen_string_literal: true

module Unitsml
  # UCUM interop (unitsml/unitsdb#190): `to_ucum` composes the UCUM code of
  # a parsed formula from the `ucum` identifiers on its units and prefixes
  # (the informative `ucum:…:code:<CODE>` reference stands in until a record
  # carries the identifier), and `from_ucum` reads a UCUM code back into a
  # formula through those same codes.
  #
  # The parser already turns "/" into negative exponents, so a formula is a
  # flat product of unit powers; nested formulas (parentheses, precedence
  # groups) are flattened. Roots, fractional powers, dimensions and numeric
  # factors have no UCUM spelling and raise UcumError.
  module Ucum
    EXPONENT = /\A[+-]?\d+\z/

    class << self
      def to_ucum(formula)
        units = flatten(formula)
        if units.empty?
          raise Errors::UcumError,
                "[unitsml] Cannot express an empty expression in UCUM."
        end

        units.map { |unit| term(unit) }.join(".")
      end

      def from_ucum(code)
        Unitsml.parse(expression_for(code))
      end

      private

      # The unit terms of a formula in order: extenders carry nothing (the
      # exponents are already signed), nested formulas are flattened.
      def flatten(formula)
        formula.value.each_with_object([]) do |node, units|
          case node
          when Unit then units << node
          when Extender then next
          when Formula then units.concat(flatten(node))
          else
            raise Errors::UcumError,
                  "[unitsml] Cannot express #{node_kind(node)} in UCUM: " \
                  "only products of unit powers have a UCUM code."
          end
        end
      end

      def node_kind(node)
        node.class.name.split("::").last
      end

      def term(unit)
        text = "#{prefix_code(unit.prefix&.prefix_name)}#{unit_code(unit)}"
        exponent = exponent(unit)
        exponent == 1 ? text : "#{text}#{exponent}"
      end

      def exponent(unit)
        raw = unit.power_numerator&.raw_value.to_s
        return 1 if raw.empty?

        unless raw.match?(EXPONENT)
          raise Errors::UcumError,
                "[unitsml] UCUM exponents are integers: #{unit.unit_name} " \
                "has power #{raw}."
        end

        Integer(raw)
      end

      def unit_code(unit)
        record = unit.unit_instance
        code = record && ucum_code(record)
        return code if code

        raise Errors::UcumError,
              "[unitsml] No UCUM code for the unit #{unit.unit_name.inspect}."
      end

      def prefix_code(name)
        return "" if name.nil?

        record = Unitsdb.prefixes.find_by_symbol_name(name)
        code = record && ucum_code(record)
        return code if code

        raise Errors::UcumError,
              "[unitsml] No UCUM code for the prefix #{name.inspect}."
      end

      # The UCUM code of a UnitsDB record: its `ucum` identifier, else the
      # code in its informative UCUM reference.
      def ucum_code(record)
        identifier_code(record) || reference_code(record)
      end

      def identifier_code(record)
        identifier = Array(record.identifiers).find { |i| i.type == "ucum" }
        return if identifier.nil? || identifier.id.to_s.empty?

        identifier.id
      end

      def reference_code(record)
        reference = Array(record.references).find { |r| r.authority == "ucum" }
        return if reference.nil?

        code_reference(reference.uri.to_s)
      end

      # The code of the informative reference "ucum:<path>:code:<code>":
      # everything after the `code` path segment. Split rather than matched,
      # so that no nested-quantifier regex runs on the reference text.
      def code_reference(uri)
        return unless uri.start_with?("ucum:")

        segments = uri.delete_prefix("ucum:").split(":", -1)
        marker = segments.index("code")
        return unless code_marker?(segments, marker)

        segments[(marker + 1)..].join(":")
      end

      # Whether the `code` segment sits after at least one non-empty path
      # segment and before a code.
      def code_marker?(segments, marker)
        marker && marker >= 1 && marker < segments.length - 1 &&
          segments[0...marker].none?(&:empty?)
      end

      # A UCUM code as a UnitsML expression: terms are joined with "*", a
      # term after "/" gets the opposite exponent, an exponent written
      # directly after the atom ("s-2", "s2") is read as the power.
      def expression_for(code)
        text = code.to_s.strip
        raise Errors::UcumError, "[unitsml] Empty UCUM code." if text.empty?

        invert = false
        text.split(/([.\/])/).reject(&:empty?).filter_map do |token|
          case token
          when "."
            invert = false
            nil
          when "/"
            invert = true
            nil
          else
            term = term_expression(token, invert, text)
            invert = false
            term
          end
        end.join("*")
      end

      def term_expression(token, invert, code)
        atom, exponent = split_atom(token)
        power = invert ? -exponent : exponent
        expression = resolve_atom(atom, code)
        power == 1 ? expression : "#{expression}^#{power}"
      end

      # "km" → ["km", 1]; "s-2" → ["s", -2]; "[degF]2" → ["[degF]", 2].
      def split_atom(token)
        unless token.start_with?("[")
          start = exponent_start(token)
          return [token, 1] if start.nil?

          return [token[0...start], Integer(token[start..])]
        end

        close = token.index("]")
        unless close
          raise Errors::UcumError,
                "[unitsml] Unterminated UCUM atom #{token.inspect}."
        end

        [token[0..close], trailing_exponent(token[(close + 1)..], token)]
      end

      # The index where a trailing signed-integer exponent starts in the
      # token ("s-2" → 1), or nil when it carries none; the atom before it is
      # always non-empty. Scanned backwards — the equivalent lazy regex
      # backtracked polynomially on long digit runs.
      def exponent_start(token)
        digits = trailing_digits_start(token)
        return unless digits
        return whole_digits_start(token) if digits.zero?

        signed = digits - 1
        signed >= 1 && sign?(token[signed]) ? signed : digits
      end

      # A token made only of digits still has a one-character atom before
      # its exponent ("99" is the atom "9" to the power 9).
      def whole_digits_start(token)
        token.length > 1 ? 1 : nil
      end

      def trailing_digits_start(token)
        start = token.length
        start -= 1 while start.positive? && token[start - 1].between?("0", "9")
        start == token.length ? nil : start
      end

      def sign?(char)
        ["+", "-"].include?(char)
      end

      def trailing_exponent(rest, token)
        return 1 if rest.empty?

        unless rest.match?(EXPONENT)
          raise Errors::UcumError,
                "[unitsml] Unexpected UCUM atom #{token.inspect}."
        end

        Integer(rest)
      end

      # The UnitsML spelling of a UCUM atom: the unit's code, or a prefix
      # code followed by a unit code ("km", "MHz", "k[degF]").
      def resolve_atom(atom, code)
        units = unit_symbols
        return units[atom] if units.key?(atom)

        resolve_prefixed(atom, units) || unknown_atom(atom, code)
      end

      def unknown_atom(atom, code)
        raise Errors::UcumError,
              "[unitsml] Unknown UCUM unit #{atom.inspect} in #{code.inspect}."
      end

      def resolve_prefixed(atom, units)
        prefixes = prefix_symbols
        prefix_codes_by_length.each do |prefix|
          next unless atom.start_with?(prefix) && atom.length > prefix.length

          unit = units[atom[prefix.length..]]
          return "#{prefixes[prefix]}#{unit}" if unit
        end
        nil
      end

      # The UCUM symbol maps are derived from the UnitsDB records and reused
      # for every atom of every from_ucum call in this Context (rebuilt when
      # the Context's UnitsDB cache is reset).
      def unit_symbols
        Context.current.unitsdb_cache[:ucum_unit_symbols] ||=
          Unitsdb.units.units.each_with_object({}) do |record, map|
            code = ucum_code(record)
            symbol = Array(record.symbols).map(&:id).first
            map[code] = symbol if code && symbol
          end
      end

      def prefix_symbols
        Context.current.unitsdb_cache[:ucum_prefix_symbols] ||=
          Unitsdb.prefixes.prefixes.each_with_object({}) do |record, map|
            code = ucum_code(record)
            symbol = Array(record.symbols).map(&:ascii).first
            map[code] = symbol if code && symbol
          end
      end

      def prefix_codes_by_length
        Context.current.unitsdb_cache[:ucum_prefix_codes_by_length] ||=
          prefix_symbols.keys.sort_by { |prefix| [-prefix.length, prefix] }
      end
    end
  end
end
