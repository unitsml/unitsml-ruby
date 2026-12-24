# frozen_string_literal: true

require "spec_helper"

RSpec.describe Unitsml::Errors::UnsafeXmlAdapterError do
  it "is a BaseError" do
    expect(described_class).to be < Unitsml::Errors::BaseError
  end

  it "names the adapter, the operation, and the remedy" do
    error = described_class.new(adapter: :nokogiri,
                                operation: "Unitsml::Unit#unit_mathml")

    expect(error.adapter).to eq(:nokogiri)
    expect(error.operation).to eq("Unitsml::Unit#unit_mathml")
    expect(error.message).to include(":nokogiri")
    expect(error.message).to include("Unitsml::Unit#unit_mathml")
    expect(error.message).to include("leptris")
  end

  it "falls back to generic wording without an operation" do
    error = described_class.new(adapter: nil)

    expect(error.message).to include("an unknown adapter")
    expect(error.message).to include("XML/MathML parsing")
  end
end
