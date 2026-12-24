# frozen_string_literal: true

require "spec_helper"

RSpec.describe Unitsml::RactorXml do
  # Runs +operation+ inside a worker Ractor and reports the guard outcome
  # without letting the exception terminate the worker thread (which would
  # print a report_on_exception backtrace for every example).
  def run_in_worker(operation)
    ractor_value(
      Ractor.new(operation) do |op|
        result = case op
                 when :guard
                   Unitsml::RactorXml.guard!("probe")
                 when :unit_mathml
                   Unitsml.parse("unitsml(km/s)").to_mathml
                 when :mml_from_xml
                   Unitsml::MathmlHelper.mml_v4_from_xml(:mi, "<mi>m</mi>")
                 end
        [:ok, result.class.name]
      rescue Unitsml::Errors::UnsafeXmlAdapterError => e
        [:unsafe_adapter, e.adapter, e.operation, e.message]
      end,
    )
  end

  # Simulates Moxml's Nokogiri fallback: the adapter Moxml resolves for
  # every Ractor becomes :nokogiri, as it does when the leptris native
  # binding is unavailable.
  def with_nokogiri_fallback
    previous = Moxml::Config.default.adapter_name
    Moxml::Config.default.default_adapter = :nokogiri
    yield
  ensure
    Moxml::Config.default.default_adapter = previous
  end

  def unsafe_result(operation)
    with_nokogiri_fallback { run_in_worker(operation)[0, 3] }
  end

  describe ".guard!" do
    it "does nothing in the main Ractor, even with the fallback adapter" do
      with_nokogiri_fallback do
        expect(described_class.guard!("probe")).to be_nil
      end
    end

    it "allows a worker Ractor whose adapter is Ractor-safe" do
      skip_unsupported_worker_ractor!

      adapter = ractor_value(Ractor.new { Unitsml::RactorXml.adapter_name }) # rubocop:disable RSpec/DescribedClass
      expect(adapter).to eq(:leptris)
      expect(run_in_worker(:guard)).to eq([:ok, "NilClass"])
    end

    it "raises a clear error in a worker with the fallback adapter" do
      skip_unsupported_worker_ractor!

      with_nokogiri_fallback do
        status, adapter, operation, message = run_in_worker(:guard)
        expect([status, adapter, operation])
          .to eq([:unsafe_adapter, :nokogiri, "probe"])
        expect(message).to include(":nokogiri", "leptris")
      end
    end
  end

  describe "worker XML/MathML parsing with the Nokogiri fallback" do
    it "raises UnsafeXmlAdapterError from Unit#unit_mathml" do
      skip_unsupported_worker_ractor!
      expect(unsafe_result(:unit_mathml)).to eq(
        [:unsafe_adapter, :nokogiri, "Unitsml::Unit#unit_mathml"],
      )
    end

    it "raises UnsafeXmlAdapterError from MathmlHelper.mml_v4_from_xml" do
      skip_unsupported_worker_ractor!
      expect(unsafe_result(:mml_from_xml)).to eq(
        [:unsafe_adapter, :nokogiri, "Unitsml::MathmlHelper.mml_v4_from_xml"],
      )
    end
  end
end
