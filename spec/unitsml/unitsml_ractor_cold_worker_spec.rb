# frozen_string_literal: true

require "spec_helper"

# The warmup contract, in a fresh process: `Unitsml.warm_for_ractors!` is the
# only main-Ractor work before the workers, which is what a cold worker sees
# in an application that renders nothing in its main Ractor.
#
# Each example reads the same probe report (see ColdWorkerProcess): the probe
# pays the warmup once per process.
RSpec.describe Unitsml do
  before do
    skip_unsupported_worker_ractor!
  end

  let(:report) { ColdWorkerProcess.run }

  it "renders UnitsML XML and MathML in a cold worker Ractor" do
    expect(report.fetch("cold")).to include(
      "xml" => report.dig("expected", "unitsml(km)", "xml"),
      "mathml" => report.dig("expected", "unitsml(km)", "mathml"),
    )
  end

  it "loads no feature in a cold worker Ractor" do
    # A worker that resolves an autoload takes the VM lock for the whole
    # require, and one that compiles model state is refused on Ruby 4.1.
    expect(report.fetch("worker_features")).to be_empty
  end

  it "warms in bounded time" do
    expect(report.fetch("warm_seconds")).to be < 120
  end

  it "renders Plurimath in a cold worker Ractor" do
    plurimath = ColdWorkerProcess.run(plurimath: true)
    expect(plurimath.dig("cold", "plurimath")).to(
      eq(plurimath.dig("expected", "unitsml(km)", "plurimath")),
    )
  end

  it "completes four concurrent cold workers in bounded time" do
    skip_unsupported_concurrent_ractor!

    concurrent = ColdWorkerProcess.run(concurrent: true)
    expect(concurrent.fetch("concurrent")).to eq(concurrent_renders(concurrent))
    expect(concurrent.fetch("concurrent_seconds")).to be < 120
  end

  def concurrent_renders(report)
    %w[unitsml(km) unitsml(degC) unitsml(kg*m/s^2) unitsml(degK)].map do |text|
      report.dig("expected", text).values_at("xml", "mathml")
    end
  end
end
