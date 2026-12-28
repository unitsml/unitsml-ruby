# frozen_string_literal: true

module Unitsml
  # Logarithmic level conversion (unitsdb schema 2.3.0): a unit carrying
  # logarithmic_conversion relates its level value L and the linear value x
  # by
  #
  #   L = coefficient * log_base(x / x0),  x = x0 * base^(L / coefficient)
  #
  # where x0 = reference_value * reference_unit (a dimensionless ratio when
  # reference_unit is absent). The relation runs in Rational arithmetic: a
  # power or logarithm that is not rational raises InexactPowerError, as a
  # fractional unit power does.
  module Logarithmic
    module_function

    # The single unit record of a formula at power 1 whose record carries a
    # logarithmic_conversion, with the prefix factor of the unit (a prefix
    # scales the level value). nil when the formula is not one such unit.
    def level_unit(formula)
      unit = level_node(formula)
      record = unit&.unit_instance
      return unless record&.logarithmic_conversion

      [record, prefix_factor(unit)]
    end

    # The formula's single Unit node at power 1, or nil.
    def level_node(formula)
      return unless formula

      terms = formula.value.grep_v(Extender)
      return unless terms.size == 1 && terms.first.is_a?(Unit)

      unit = terms.first
      power = unit.power_numerator
      return unless power.nil? || power.raw_value.to_s == "1"

      unit
    end

    def prefix_factor(unit)
      return Rational(1) unless unit.prefix

      Rational(unit.prefix.base)**unit.prefix.power
    end

    # The canonical SI value of a level value.
    def si_from_level(source, value)
      record, prefix = source
      x = linear_from_level(record, Rational(value) * prefix)
      factor, offset = reference_factor(record)
      (x * factor) + offset
    end

    # The level value in the target's units for a canonical SI value.
    def level_from_si(target, si_value)
      record, prefix = target
      factor, offset = reference_factor(record)
      level_from_linear(record, (si_value - offset) / factor) / prefix
    end

    # x0 * base^(L / k).
    def linear_from_level(record, level)
      conversion = record.logarithmic_conversion
      x0 = Rational(conversion.reference_value || 1)
      x0 * base_power(conversion.base,
                      level / Rational(conversion.coefficient))
    end

    # k * log_base(x / x0).
    def level_from_linear(record, linear)
      conversion = record.logarithmic_conversion
      x0 = Rational(conversion.reference_value || 1)
      Rational(conversion.coefficient) *
        base_log(conversion.base, linear / x0)
    end

    # [factor, offset] of the reference unit; [1, 0] for a dimensionless
    # ratio.
    def reference_factor(record)
      reference = record.logarithmic_conversion.reference_unit
      return [Rational(1), Rational(0)] unless reference

      target = Unitsml::Unitsdb.units.find_by_id(reference.id)
      unless target
        raise Errors::ConversionError,
              "unknown logarithmic reference unit #{reference.id.inspect}"
      end

      Conversion.record_factor(target, 1)
    end

    def base_power(base, exponent)
      case base
      when "10"
        unless exponent.denominator == 1
          raise Errors::InexactPowerError,
                "10 raised to #{exponent} is not rational"
        end
        Rational(10)**exponent
      when "e"
        return Rational(1) if exponent.zero?

        raise Errors::InexactPowerError,
              "e raised to #{exponent} is not rational"
      else
        raise Errors::ConversionError,
              "unknown logarithmic base #{base.inspect}"
      end
    end

    def base_log(base, ratio)
      if ratio <= 0
        raise Errors::ConversionError,
              "the logarithm of #{ratio} is not defined"
      end

      case base
      when "10"
        exponent = log10_exponent(ratio)
        return exponent if exponent

        raise Errors::InexactPowerError,
              "the base-10 logarithm of #{ratio} is not rational"
      when "e"
        return Rational(0) if ratio == 1

        raise Errors::InexactPowerError,
              "the natural logarithm of #{ratio} is not rational"
      else
        raise Errors::ConversionError,
              "unknown logarithmic base #{base.inspect}"
      end
    end

    # The integer n with ratio = 10^n, or nil when there is none.
    def log10_exponent(ratio)
      return 0 if ratio == 1
      return log10_integer(ratio.numerator) if ratio.denominator == 1
      return unless ratio.numerator == 1

      exponent = log10_integer(ratio.denominator)
      exponent && -exponent
    end

    def log10_integer(number)
      exponent = 0
      while (number % 10).zero?
        number /= 10
        exponent += 1
      end
      exponent if number == 1
    end
  end
end
