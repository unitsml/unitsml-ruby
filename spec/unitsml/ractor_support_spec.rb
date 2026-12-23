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

  describe ".cache_fetch" do
    let(:slot) { :__unitsml_ractor_support_spec__ }

    after { described_class.cache_delete(slot) }

    it "stores the block result on first call" do
      calls = 0
      fetch = -> { described_class.cache_fetch(slot) { calls += 1 } }

      expect([fetch.call, fetch.call, calls]).to eq([1, 1, 1])
    end

    it "shares the slot across Fibers of the thread" do
      described_class.cache_write(slot, :shared)

      value = Fiber.new { described_class.cache_read(slot) }.resume

      expect(value).to eq(:shared)
    end

    it "keeps the slot local to the thread" do
      described_class.cache_write(slot, :main)

      other = Thread.new { described_class.cache_read(slot) }.value

      expect(other).to be_nil
    end

    it "clears the slot" do
      described_class.cache_write(slot, :value)
      described_class.cache_delete(slot)

      expect(described_class.cache_read(slot)).to be_nil
    end
  end
end
