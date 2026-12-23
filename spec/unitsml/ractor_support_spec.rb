# frozen_string_literal: true

require "spec_helper"

RSpec.describe Unitsml::RactorSupport do
  describe ".main_ractor?" do
    it "is true in the main Ractor" do
      expect(described_class.main_ractor?).to be(true)
      expect(described_class.worker_ractor?).to be(false)
    end

    it "is false in a worker Ractor" do
      skip "Ractor is required" unless defined?(Ractor) &&
        Ractor.respond_to?(:new)

      # Ractor blocks do not see described_class from the example group.
      value = ractor_value(Ractor.new { Unitsml::RactorSupport.main_ractor? }) # rubocop:disable RSpec/DescribedClass
      expect(value).to be(false)
    end
  end
end
