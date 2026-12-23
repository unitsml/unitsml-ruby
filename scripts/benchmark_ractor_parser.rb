# frozen_string_literal: true

# Benchmarks the two parser engines the AsciiUnits PARG artifact exposes.
#
# Main-Ractor parses use the native engine; worker Ractors use the pure-Ruby
# engine because the native/FFI engine's handles and buffers are process-level
# state (see Unitsml::Parser#parse_tree). Run from the repository root:
#
#   bundle exec ruby scripts/benchmark_ractor_parser.rb [iterations]
#
# This is the measurement behind the "Ractor support" note in
# docs/README.adoc: worker Ractors trade parse throughput for Ractor safety.

require "unitsml"

EXPRESSIONS = [
  "m",
  "kg*m/s^2",
  "degC",
  "mol/(m^2*s)",
].freeze

def measure(artifact, mode, iterations)
  started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
  iterations.times do
    EXPRESSIONS.each { |text| artifact.parse("expression", text, mode: mode) }
  end
  elapsed = Process.clock_gettime(Process::CLOCK_MONOTONIC) - started
  parses = iterations * EXPRESSIONS.length
  elapsed / parses
end

iterations = Integer(ARGV.fetch(0, 50))
artifact = Unitsml::Parser.artifact

# Warm up both engines before timing.
%i[native ruby].each do |mode|
  EXPRESSIONS.each { |text| artifact.parse("expression", text, mode: mode) }
end

timings = %i[native ruby].to_h do |mode|
  [mode, measure(artifact, mode, iterations)]
end

timings.each do |mode, seconds_per_parse|
  puts format("%<mode>-6s %<ms>.2f ms/parse",
              mode: mode, ms: seconds_per_parse * 1000)
end
puts format("slowdown: %<ratio>.1fx", ratio: timings[:ruby] / timings[:native])
