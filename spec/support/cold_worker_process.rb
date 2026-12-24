# frozen_string_literal: true

require "open3"
require "json"

# Runs the cold-worker probe in a fresh process.
#
# The warmup contract is about a process that has never rendered anything in
# its main Ractor beyond `Unitsml.warm_for_ractors!`. An in-process example
# cannot reconstruct that once the suite has run, so the probe is a fresh
# interpreter that reports what its worker Ractors did.
#
# One probe run per options hash: the warmup it measures costs seconds, and
# every example reads the same report.
module ColdWorkerProcess
  DEFAULT_TIMEOUT = 600

  # Reports, as a Hash:
  #
  # * "warm_seconds" — the warmup's own cost;
  # * "cold" — what a single cold worker rendered, with the main-Ractor
  #   rendering of the same expression under "expected" for comparison;
  # * "worker_features" — the features the worker phase loaded, by basename,
  #   which is the "no worker autoloads shared model state" claim;
  # * "concurrent" / "concurrent_seconds" — four cold workers, when the probe
  #   is asked for concurrency (the known OS-specific hang keeps that off
  #   macOS and Windows).
  PROBE = <<~RUBY
    require "json"
    require "unitsml"

    concurrent = ENV.fetch("PROBE_CONCURRENT", "0") == "1"
    plurimath = ENV.fetch("PROBE_PLURIMATH", "0") == "1"
    inputs = ["unitsml(km)", "unitsml(degC)", "unitsml(kg*m/s^2)", "unitsml(degK)"]

    # Ractor#value arrived with Ruby 4.0; older rubies hand off via #take.
    ractor_value = lambda do |ractor|
      ractor.respond_to?(:value) ? ractor.value : ractor.take
    end

    started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    Unitsml.warm_for_ractors!(plurimath: plurimath)
    report = { "warm_seconds" => Process.clock_gettime(Process::CLOCK_MONOTONIC) - started }

    # The worker phase runs before any other main-Ractor render, so the only
    # main-Ractor work behind it is the warmup.
    loaded = $LOADED_FEATURES.dup
    report["cold"] = ractor_value.call(Ractor.new(["unitsml(km)", plurimath]) do |text, with_plurimath|
      formula = Unitsml.parse(text)
      rendered = { "xml" => formula.to_xml, "mathml" => formula.to_mathml }
      rendered["plurimath"] = formula.to_plurimath.to_asciimath if with_plurimath
      rendered
    end)
    report["worker_features"] = ($LOADED_FEATURES - loaded).map { |path| File.basename(path) }
    report["worker_requires"] = report["worker_features"].size

    if concurrent
      started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
      report["concurrent"] = inputs.map do |text|
        ractor_value.call(Ractor.new(text) do |expression|
          formula = Unitsml.parse(expression)
          [formula.to_xml, formula.to_mathml]
        end)
      end
      report["concurrent_seconds"] =
        Process.clock_gettime(Process::CLOCK_MONOTONIC) - started
    end

    expected = inputs.to_h do |text|
      formula = Unitsml.parse(text)
      [text, { "xml" => formula.to_xml, "mathml" => formula.to_mathml }]
    end
    expected["unitsml(km)"]["plurimath"] =
      Unitsml.parse("unitsml(km)").to_plurimath.to_asciimath if plurimath
    report["expected"] = expected

    puts JSON.generate(report)
  RUBY

  module_function

  def run(concurrent: false, plurimath: false, timeout: DEFAULT_TIMEOUT)
    reports[[concurrent, plurimath]] ||=
      launch(concurrent: concurrent, plurimath: plurimath, timeout: timeout)
  end

  def reports
    @reports ||= {}
  end

  def launch(concurrent:, plurimath:, timeout:)
    Open3.popen3(
      environment(concurrent, plurimath), RbConfig.ruby, "-I", lib_dir, "-e",
      PROBE
    ) do |stdin, stdout, stderr, wait|
      stdin.close
      capture(stdout, stderr, wait, timeout)
    end
  end

  def capture(stdout, stderr, wait, timeout)
    output = Thread.new { stdout.read }
    errors = Thread.new { stderr.read }
    finish(wait, timeout)
    verify!(output.value, errors.value, wait)
    JSON.parse(output.value.lines.last)
  end

  def finish(wait, timeout)
    return if wait.join(timeout)

    Process.kill("KILL", wait.pid)
    raise "cold worker probe timed out after #{timeout}s"
  end

  def verify!(output, errors, wait)
    return if wait.value.success?

    raise "cold worker probe failed:\n#{output}\n#{errors}"
  end

  def environment(concurrent, plurimath)
    {
      "PROBE_CONCURRENT" => concurrent ? "1" : "0",
      "PROBE_PLURIMATH" => plurimath ? "1" : "0",
    }
  end

  def lib_dir
    File.expand_path("../../lib", __dir__)
  end
end
