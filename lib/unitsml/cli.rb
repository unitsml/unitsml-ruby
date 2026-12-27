# frozen_string_literal: true

require "json"
require "optparse"

module Unitsml
  # The unitsml command line (unitsml-ruby#183): parse and render unit
  # expressions, convert quantities (with equivalences), and look UnitsDB
  # records up.
  class CLI
    FORMATS = %w[xml mathml latex asciimath html unicode].freeze
    EQUIVALENCES = Equivalency::NAMES.map(&:to_s).freeze

    USAGE = <<~TEXT
      Usage: unitsml COMMAND [options]

      Commands:
        parse EXPRESSION     parse a unitsml(...) expression and summarise it
        convert VALUE UNIT   convert a quantity: unitsml convert 100 km/h --to m/s
        lookup QUERY         find UnitsDB units, quantities, prefixes or dimensions
        version              print the gem version
        help [COMMAND]       show this help

      Run unitsml help COMMAND for a command's options.
    TEXT

    HELP = {
      "parse" => <<~TEXT,
        Usage: unitsml parse EXPRESSION [--format FORMAT] [--json]

        Parses a unitsml(EXPRESSION) string. Without --format it prints the
        normalised text, the dimension and the primary quantity kind.
        --format renders one format: #{FORMATS.join(', ')}.
        --json prints a JSON object (expression, norm_text, dimension_id,
        dimension_vector, quantity_kind and, with --format, format and render).
      TEXT
      "convert" => <<~TEXT,
        Usage: unitsml convert VALUE UNIT --to TARGET [options]

        Converts VALUE in UNIT to TARGET. VALUE is an integer, a decimal or a
        rational ("100", "1.5", "3/2"). Without --decimal the exact rational
        is printed; --decimal prints the float.

        Options:
          --to TARGET          target unit expression (required)
          --equivalence NAME   convert across dimensions: #{EQUIVALENCES.join(', ')}
          --definitions FILE   XML with a <Unit xml:id="..."><Conversions>
                               Float64ConversionFrom definition; xml:id must be
                               the unit's identifier or symbol id
          --decimal            print the result as a decimal
          --json               print a JSON object
      TEXT
      "lookup" => <<~TEXT,
        Usage: unitsml lookup QUERY [--quantities | --prefixes | --dimensions] [--json]

        Finds a UnitsDB record by symbol, name or identifier. The default
        collection is units; --quantities, --prefixes and --dimensions
        select the others.
      TEXT
    }.freeze

    def self.run(argv, out: $stdout, err: $stderr)
      new(out: out, err: err).run(argv.dup)
    end

    def initialize(out: $stdout, err: $stderr)
      @out = out
      @err = err
    end

    def run(argv)
      catch(:done) { dispatch(argv.shift, argv) }
    rescue OptionParser::ParseError => e
      fail_command(2, e.message)
    rescue Unitsml::Errors::BaseError => e
      fail_command(1, e.message)
    end

    private

    def dispatch(command, argv)
      case command
      when nil, "help", "-h", "--help" then help(argv.shift)
      when "version", "--version", "-v" then version
      else subcommand(command, argv)
      end
    end

    def subcommand(command, argv)
      case command
      when "parse" then parse_command(argv)
      when "convert" then convert_command(argv)
      when "lookup" then lookup_command(argv)
      else unknown_command(command)
      end
    end

    def fail_command(status, message)
      @err.puts("unitsml: #{message}")
      status
    end

    def help(command)
      @out.puts(HELP.fetch(command, USAGE))
      0
    end

    def help_and_stop(command)
      @out.puts(HELP.fetch(command))
      throw :done, 0
    end

    def version
      @out.puts(Unitsml::VERSION)
      0
    end

    def unknown_command(command)
      @err.puts("unitsml: unknown command #{command.inspect}")
      @err.puts(USAGE)
      2
    end

    def parse_command(argv)
      options = parse_options(argv)
      raise OptionParser::MissingArgument, "EXPRESSION" if argv.empty?

      formula = Unitsml.parse(argv.first)
      quantity = Quantity.new(value: 0, unit: formula)
      @out.puts(parse_output(formula, quantity, options))
      0
    end

    def parse_options(argv)
      options = { format: nil, json: false }
      parser = OptionParser.new do |o|
        o.banner = "Usage: unitsml parse EXPRESSION [--format FORMAT] [--json]"
        o.on("--format FORMAT", FORMATS) { |v| options[:format] = v }
        o.on("--json") { options[:json] = true }
        o.on("-h", "--help") { help_and_stop("parse") }
      end
      parser.parse!(argv)
      options
    end

    def parse_output(formula, quantity, options)
      return parse_json(formula, quantity, options) if options[:json]

      parse_text(formula, quantity, options)
    end

    def parse_text(formula, quantity, options)
      return render(formula, options[:format]) if options[:format]

      ["norm_text: #{formula.norm_text}",
       "dimension:  #{quantity.dimension_id || '-'}",
       "kind:       #{quantity.primary_kind&.name || '-'}"].join("\n")
    end

    def parse_json(formula, quantity, options)
      payload = {
        expression: formula.norm_text,
        norm_text: formula.norm_text,
        dimension_id: quantity.dimension_id,
        dimension_vector: quantity.dimension_vector,
        quantity_kind: quantity.primary_kind&.name,
      }
      if options[:format]
        payload[:format] = options[:format]
        payload[:render] = render(formula, options[:format])
      end
      JSON.generate(payload)
    end

    def render(formula, format)
      formula.public_send("to_#{format}").to_s
    end

    def convert_command(argv)
      options = convert_options(argv)
      raise OptionParser::MissingArgument, "VALUE UNIT" if argv.length < 2
      raise OptionParser::MissingArgument, "--to" unless options[:target]

      result = convert_result(argv, options)
      @out.puts(convert_output(result, options))
      0
    end

    def convert_options(argv)
      options = { target: nil, equivalence: nil, definitions: nil,
                  decimal: false, json: false }
      convert_parser(options).parse!(argv)
      options
    end

    def convert_parser(options)
      OptionParser.new do |o|
        o.banner = "Usage: unitsml convert VALUE UNIT --to TARGET [options]"
        store_option(o, options, "--to TARGET", :target)
        equivalence_option(o, options)
        store_option(o, options, "--definitions FILE", :definitions)
        flag_option(o, options, "--decimal", :decimal)
        flag_option(o, options, "--json", :json)
        o.on("-h", "--help") { help_and_stop("convert") }
      end
    end

    def store_option(parser, options, flag, key)
      parser.on(flag) { |value| options[key] = value }
    end

    def flag_option(parser, options, flag, key)
      parser.on(flag) { options[key] = true }
    end

    def equivalence_option(parser, options)
      parser.on("--equivalence NAME", EQUIVALENCES) do |value|
        options[:equivalence] = value.to_sym
      end
    end

    def convert_result(argv, options)
      Quantity.new(value: parse_value(argv[0]), unit: argv[1]).convert_to(
        options[:target],
        definitions: load_definitions(options[:definitions]),
        equivalence: options[:equivalence],
      )
    end

    def convert_output(result, options)
      return convert_json(result) if options[:json]

      convert_text(result, options[:decimal])
    end

    def parse_value(text)
      Integer(text)
    rescue ArgumentError
      begin
        Rational(text)
      rescue ArgumentError, ZeroDivisionError
        raise OptionParser::InvalidArgument, "value #{text.inspect}"
      end
    end

    def convert_text(result, decimal)
      value = decimal ? result.value.to_f.to_s : result.value.to_s
      "#{value} #{result.norm_text}"
    end

    def convert_json(result)
      JSON.generate(value: result.value.to_s,
                    decimal: result.value.to_f.to_s,
                    unit: result.norm_text)
    end

    # The XML is one UnitsML Unit document; its Float64ConversionFrom
    # definition applies to the unit its xml:id names (the unit's
    # identifier or symbol id).
    def load_definitions(path)
      return if path.nil?

      unit = Model::Unit.from_xml(File.read(path))
      definition = unit.conversions&.float64_conversion_from
      unless unit.id && definition
        raise OptionParser::InvalidArgument,
              "--definitions needs a Unit xml:id and a Float64ConversionFrom"
      end

      { unit.id.to_s => Conversion::Definition.new(definition) }
    end

    def lookup_command(argv)
      options = lookup_options(argv)
      raise OptionParser::MissingArgument, "QUERY" if argv.empty?

      record = find_record(options[:collection], argv.first)
      unless record
        message = "no #{options[:collection]} record matches " \
                  "#{argv.first.inspect}"
        return fail_command(1, message)
      end

      @out.puts(lookup_output(record, options))
      0
    end

    def lookup_options(argv)
      options = { collection: :units, json: false }
      lookup_parser(options).parse!(argv)
      options
    end

    def lookup_parser(options)
      OptionParser.new do |o|
        o.banner = "Usage: unitsml lookup QUERY " \
                   "[--quantities|--prefixes|--dimensions] [--json]"
        o.on("--quantities") { options[:collection] = :quantities }
        o.on("--prefixes") { options[:collection] = :prefixes }
        o.on("--dimensions") { options[:collection] = :dimensions }
        o.on("--json") { options[:json] = true }
        o.on("-h", "--help") { help_and_stop("lookup") }
      end
    end

    def lookup_output(record, options)
      return lookup_json(record, options[:collection]) if options[:json]

      lookup_text(record, options[:collection])
    end

    def find_record(collection, query)
      case collection
      when :units then find_unit(query)
      when :quantities then find_quantity(query)
      when :prefixes then find_prefix(query)
      when :dimensions then find_dimension(query)
      end
    end

    def find_unit(query)
      Unitsdb.units.find_by_symbol_id(query) ||
        Unitsdb.units.find_by_id(query) ||
        Unitsdb.units.current_first.find do |unit|
          Array(unit.names).any? { |name| name.value.casecmp?(query) }
        end
    end

    def find_quantity(query)
      Unitsdb.quantities.find_by_id(query) ||
        Unitsdb.quantities.find_by_name(query)
    end

    def find_prefix(query)
      Unitsdb.prefixes.find_by_symbol_name(query) ||
        Unitsdb.prefixes.find_by_id(query) ||
        Unitsdb.prefixes.prefixes.find do |prefix|
          Array(prefix.names).any? { |name| name.value.casecmp?(query) }
        end
    end

    def find_dimension(query)
      Unitsdb.dimensions.find_by_id(query) ||
        Unitsdb.dimensions.dimensions.find do |dimension|
          dimension.short&.casecmp?(query) ||
            Array(dimension.names).any? { |name| name.value.casecmp?(query) }
        end
    end

    def lookup_text(record, collection)
      case collection
      when :units then unit_text(record)
      when :quantities then quantity_text(record)
      when :prefixes then prefix_text(record)
      when :dimensions then dimension_text(record)
      end
    end

    def unit_text(record)
      lines = [
        ["unit", record.short],
        ["names", names_text(record)],
        ["symbols", symbol_ids(record)],
        ["ids", identifier_text(record.identifiers)],
        ["kind", QuantityKind.primary_for(record)&.name || "-"],
        ["scale", reference_text(record.scale_reference)],
        ["system", reference_text(record.unit_system_reference)],
        ["root", record.root.inspect],
      ]
      lines_to_text(lines)
    end

    def quantity_text(record)
      lines = [
        ["quantity", record.short || "-"],
        ["names", names_text(record)],
        ["ids", identifier_text(record.identifiers)],
        ["dimension", record.dimension_reference&.id || "-"],
      ]
      lines_to_text(lines)
    end

    def prefix_text(record)
      lines = [
        ["prefix", record.short],
        ["symbols", Array(record.symbols).map(&:ascii).join(", ")],
        ["value", "#{record.base}^#{record.power}"],
        ["ids", identifier_text(record.identifiers)],
      ]
      lines_to_text(lines)
    end

    def dimension_text(record)
      lines = [
        ["dimension", record.id || "-"],
        ["short", record.short || "-"],
        ["names", names_text(record)],
      ]
      lines_to_text(lines)
    end

    def lines_to_text(lines)
      lines.map { |label, value| "#{label}:".ljust(11) + value.to_s }
        .join("\n")
    end

    def names_text(record)
      Array(record.names).map(&:value).uniq.join(", ")
    end

    def symbol_ids(record)
      Array(record.symbols).map(&:id).join(", ")
    end

    def identifier_text(identifiers)
      identifier_list(identifiers).join(", ")
    end

    def identifier_list(identifiers)
      Array(identifiers).map { |i| "#{i.type}:#{i.id}" }
    end

    def reference_text(reference)
      Array(reference).map(&:id).join(", ")
    end

    def lookup_json(record, collection)
      payload = { collection: collection, short: record.short,
                  names: Array(record.names).map(&:value).uniq,
                  ids: identifier_list(record.identifiers) }
      payload.merge!(unit_json(record)) if collection == :units
      JSON.generate(payload)
    end

    def unit_json(record)
      { symbols: symbol_list(record),
        quantity_kind: QuantityKind.primary_for(record)&.name,
        scale: reference_text(record.scale_reference),
        system: reference_text(record.unit_system_reference),
        root: record.root }
    end

    def symbol_list(record)
      Array(record.symbols).map(&:id)
    end
  end
end
