# frozen_string_literal: true

# Reproducible unitsml-ruby benchmark (unitsml-ruby#184): cold start, parse,
# render, conversion and equivalency throughput, and memory.
#
#   bundle exec ruby scripts/benchmark_unitsml.rb [rounds]
#
# One round is one pass over a 10-expression corpus, so the default 1000
# rounds is 10_000 operations per throughput row. Cold start is the median
# of 5 fresh processes. Every run prints the versions it measured with; the
# numbers quoted in docs/README.adoc come from this script (nightly,
# informational — never a gate).

require "etc"
require "open3"
require "unitsdb/version"
require "unitsml"

PARSE_CORPUS = %w[m kg*m/s^2 degC mol/(m^2*s) km/h nm THz J K degK].freeze
CONVERSIONS = {
  "km/h" => "m/s", "nm" => "m", "THz" => "Hz", "J" => "N*m", "kg" => "g",
  "K" => "degC", "degC" => "K", "m/s" => "km/h", "cm^-1" => "m^-1",
  "GHz" => "Hz",
}.freeze
EQUIVALENCES = {
  ["nm", "THz"] => :spectral, ["nm", "J"] => :spectral,
  ["cm^-1", "GHz"] => :spectral, ["THz", "J"] => :spectral,
  ["kg", "J"] => :mass_energy, ["J", "kg"] => :mass_energy,
  ["K", "J"] => :temperature_energy, ["degC", "J"] => :temperature_energy,
  ["J", "K"] => :temperature_energy, ["m", "m"] => :spectral,
}.freeze
UCUM_TO_CORPUS = %w[
  kg*m/s^2 km/h MHz um degC degK m^2 N mol/(m^2*s) J
].freeze
UCUM_FROM_CORPUS = %w[
  kg.m.s-2 km.h-1 MHz Cel [degF] m2 um min K N
].freeze

def rss_mb
  Integer(`ps -o rss= -p #{Process.pid}`) / 1024.0
rescue StandardError
  Float::NAN
end

def probe(code)
  out, err, status = Open3.capture3(RbConfig.ruby, "-e", code)
  abort "cold start probe failed: #{err}" unless status.success?

  out
end

def cold_start(code, samples = 5)
  timings = samples.times.map do
    started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    probe(code)
    Process.clock_gettime(Process::CLOCK_MONOTONIC) - started
  end
  timings.sort[timings.length / 2]
end

def row(label, operations, elapsed, objects, rss)
  puts format("%-26s %6d ops %7.3f s %9.0f ops/s %8.1f us/op %8.0f obj/op %8.1f MB",
              label, operations, elapsed, operations / elapsed,
              elapsed / operations * 1_000_000, objects.to_f / operations, rss)
end

def elapsed
  started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
  yield
  Process.clock_gettime(Process::CLOCK_MONOTONIC) - started
end

def throughput(label, operations_per_round, rounds)
  # Warm lazy model/engine compilation (notably Mml V4 registration) so the
  # timed window measures steady-state work; cold start measures first use.
  yield
  GC.start
  objects_before = GC.stat(:total_allocated_objects)
  seconds = elapsed { rounds.times { yield } }
  row(label, operations_per_round * rounds, seconds,
      GC.stat(:total_allocated_objects) - objects_before, rss_mb)
end

def gem_version(name)
  Gem.loaded_specs.fetch(name).version.to_s
rescue KeyError
  "unknown"
end

def cpu_model
  if RUBY_PLATFORM.include?("darwin")
    `sysctl -n machdep.cpu.brand_string 2>/dev/null`.strip
  elsif File.exist?("/proc/cpuinfo")
    File.read("/proc/cpuinfo")[/model name\s*:\s*(.+)/, 1]&.strip
  end
end

rounds = Integer(ARGV.fetch(0, 1000))
unitsdb_version = Unitsdb::UNITS_DATA_VERSION

puts "unitsml #{Unitsml::VERSION}, unitsdb data #{unitsdb_version}, " \
     "lutaml #{gem_version('lutaml')}, ruby #{RUBY_VERSION} " \
     "(#{RUBY_PLATFORM}), #{rounds} rounds"
puts "hardware: #{cpu_model} x #{Etc.nprocessors} cores"
puts

interpreter = cold_start("")
loading = cold_start('require "unitsml"')
first_parse = cold_start('require "unitsml"; Unitsml.parse("kg*m/s^2").to_xml')
loaded_rss = probe('require "unitsml"; Unitsml.parse("kg*m/s^2"); ' \
                  "print `ps -o rss= -p #{Process.pid}`").to_i / 1024.0
puts format("cold start: interpreter %.3f s, require %.3f s, " \
            "require + first parse (data load) %.3f s, RSS after load %.1f MB",
            interpreter, loading, first_parse, loaded_rss)
puts

formulas = PARSE_CORPUS.map { |text| Unitsml.parse(text) }
quantities = CONVERSIONS.map do |from, to|
  [Unitsml::Quantity.new(value: 42, unit: from), to]
end
equivalents = EQUIVALENCES.map do |(from, to), equivalence|
  [Unitsml::Quantity.new(value: 42, unit: from), to, equivalence]
end

ucum_formulas = UCUM_TO_CORPUS.map { |text| Unitsml.parse(text) }

throughput("parse", PARSE_CORPUS.length, rounds) do
  PARSE_CORPUS.each { |text| Unitsml.parse(text) }
end
throughput("render LaTeX", formulas.length, rounds) do
  formulas.each(&:to_latex)
end
throughput("render MathML", formulas.length, rounds) do
  formulas.each(&:to_mathml)
end
throughput("render AsciiMath", formulas.length, rounds) do
  formulas.each(&:to_asciimath)
end
throughput("render HTML", formulas.length, rounds) do
  formulas.each(&:to_html)
end
throughput("render Unicode", formulas.length, rounds) do
  formulas.each(&:to_unicode)
end
throughput("render UnitsML XML", formulas.length, rounds) do
  formulas.each(&:to_xml)
end
throughput("convert (canonical)", quantities.length, rounds) do
  quantities.each { |quantity, target| quantity.convert_to(target) }
end
throughput("convert (equivalence)", equivalents.length, rounds) do
  equivalents.each do |quantity, target, equivalence|
    quantity.convert_to(target, equivalence: equivalence)
  end
end
throughput("to_ucum", ucum_formulas.length, rounds) do
  ucum_formulas.each { |formula| Unitsml.to_ucum(formula) }
end
throughput("from_ucum", UCUM_FROM_CORPUS.length, rounds) do
  UCUM_FROM_CORPUS.each { |code| Unitsml.from_ucum(code) }
end
