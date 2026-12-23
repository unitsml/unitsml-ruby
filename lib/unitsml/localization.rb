# frozen_string_literal: true

require "unitsdb_locale"

module Unitsml
  # Localized rendering through the unitsdb-locale model
  # (unitsml/unitsdb-locale): parsed expressions adapt to the model's
  # identities — unitsdb identities only, never CLDR or other source ids —
  # and render through its formatter against its sealed conformance corpus.
  # The model reuses the UnitsDB lexical names and supplies the per-locale
  # forms, plural categories and fallback chains.
  module Localization
    CORPUS_SLOT = :__unitsml_localization_corpus__
    CORPUS_DIR_SLOT = :__unitsml_localization_corpus_dir__
    FORMATTER_SLOT = :__unitsml_localization_formatter__
    PLURAL_SOURCE_SLOT = :__unitsml_localization_plural_source__

    module_function

    # The unitsdb-locale gem's sealed conformance corpus.
    def corpus
      RactorSupport.cache_fetch(CORPUS_SLOT) do
        UnitsdbLocale::Corpus.load(corpus_dir)
      end
    end

    def corpus_dir
      RactorSupport.cache_fetch(CORPUS_DIR_SLOT) do
        source = UnitsdbLocale::Formatter.instance_method(:format).source_location&.first
        if source
          File.expand_path("../../conformance", File.dirname(source))
        else
          File.join(
            Gem::Specification.find_by_name("unitsdb-locale").gem_dir, "conformance",
          )
        end
      end
    end

    # The model's provider interface: plural categories come from the
    # caller's locale data source (the model is provider-agnostic). Set a
    # callable once, or pass the category per call.
    def configure_plural_source(callable)
      RactorSupport.cache_write(PLURAL_SOURCE_SLOT, callable)
    end

    def plural_category(number, locale)
      source = RactorSupport.cache_read(PLURAL_SOURCE_SLOT)
      raise NotImplementedError, "no plural-category source configured" unless source

      source.call(number, locale)
    end

    def formatter
      RactorSupport.cache_fetch(FORMATTER_SLOT) do
        UnitsdbLocale::Formatter.new(corpus)
      end
    end

    # A parsed unit as the model's identity: {unit: "u:gram", prefix: "p:kilo",
    # power: 1}. UnitsDB identifiers only.
    def identity(unit)
      UnitsdbLocale::Identity.new(
        unit: unitsml_identifier(unit.unit_instance),
        prefix: unit.prefix && unitsml_identifier(unit.prefix.prefix_instance),
        power: power_of(unit),
      )
    end

    # A parsed formula's units as the model's expression: a quotient of
    # products — positive powers in the numerator, negative powers in the
    # denominator.
    def expression(formula)
      terms = formula.extract_units(formula.value).map do |unit|
        [identity(unit), power_of(unit)]
      end
      UnitsdbLocale::Expression.new(
        numerator: terms.select { |_, power| power >= 0 }.map(&:first),
        denominator: terms.select { |_, power| power < 0 }
          .map { |unit, power| with_power(unit, -power) },
      )
    end

    # The localized display name of a parsed unit or formula.
    def display_name(subject, locale:, width: :long, features: {}, symbol: nil)
      case subject
      when Unitsml::Unit
        formatter.display_name(identity(subject), locale: locale, width: width,
                                                    features: features, symbol: symbol)
      when Unitsml::Formula
        units = subject.extract_units(subject.value)
        if units.length == 1
          formatter.display_name(identity(units.first), locale: locale, width: width,
                                                        features: features, symbol: symbol)
        else
          formatter.format_expression(expression(subject), locale: locale,
                                                                 width: width,
                                                                 symbols: Array(symbol))
        end
      end
    end

    # A number and a parsed unit or formula as a localized string. The
    # plural category comes from the caller (or the configured source).
    def format(subject, number:, locale:, plural_category: nil, width: :long,
               features: {}, symbol: nil)
      formatter.format(
        identity_for(subject),
        number: number,
        plural_category: (plural_category || plural_category(number, locale)),
        locale: locale,
        width: width,
        features: features,
        symbol: symbol,
      )
    end

    # A number and a parsed formula as a localized composed expression.
    def format_expression(formula, number: nil, locale:, width: :long, symbols: {})
      formatter.format_expression(
        expression(formula),
        number: number,
        locale: locale,
        width: width,
        symbols: symbols,
      )
    end

    # The unitsml identifier of a UnitsDB record ("u:meter", "p:kilo").
    def unitsml_identifier(record)
      record.identifiers.find { |identifier| identifier.type == "unitsml" }&.id
    end

    # The unit's exponent as an Integer (nil and empty exponents are 1).
    def power_of(unit)
      value = unit.power_numerator&.value
      return 1 if value.nil?

      value.to_s.to_i
    end

    def with_power(unit_identity, power)
      UnitsdbLocale::Identity.new(unit: unit_identity.unit, prefix: unit_identity.prefix,
                                  power: power)
    end

    def identity_for(subject)
      case subject
      when Unitsml::Unit
        identity(subject)
      when Unitsml::Formula
        units = subject.extract_units(subject.value)
        identity(units.first) if units.length == 1
      end
    end
  end
end
