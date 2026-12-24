# frozen_string_literal: true

require "spec_helper"

RSpec.describe Unitsml::Configuration do
  describe ".register_model" do
    context "with a Unitsdb::* subclass" do
      it "registers the model under the given id" do
        klass = Class.new(Unitsdb::Unit)
        described_class.register_model(klass, id: :test_unit)

        expect(described_class.registered_models[:test_unit]).to eq(klass)
      ensure
        described_class.registered_models.delete(:test_unit)
      end
    end

    context "with a class that is not a Unitsdb::* subclass" do
      it "raises InvalidModelError" do
        expect do
          described_class.register_model(Class.new(Object), id: :bad)
        end.to raise_error(Unitsml::Errors::InvalidModelError, /UnitsML model/)
      end
    end

    context "with a non-class argument" do
      it "raises InvalidModelError" do
        expect do
          described_class.register_model("not a class", id: :bad)
        end.to raise_error(Unitsml::Errors::InvalidModelError)
      end
    end
  end

  describe ".build_context" do
    it "produces a context whose id matches CONTEXT_ID" do
      context = described_class.context(force_populate: true)

      expect(context.id).to eq(described_class::CONTEXT_ID)
    end

    it "is idempotent across calls" do
      first = described_class.context(force_populate: true)
      second = described_class.context(force_populate: true)

      expect(second.id).to eq(first.id)
    end
  end

  describe ".context keyed per Unitsml Context" do
    # The model types an explicit Context's register substitutes.
    def substituted_types(register)
      register.substitutions.map(&:to_type)
    end

    # The register of a fresh explicit Context, built on demand.
    def explicit_register
      Unitsml::Context.with(Unitsml::Context.new) { described_class.context }
    end

    # The Context's register after +model+ is registered under :unit.
    def registered_register(context, model, force_populate: false)
      Unitsml::Context.with(context) do
        described_class.register_model(model, id: :unit)
        described_class.context(force_populate: force_populate)
      end
    end

    it "gives the ambient Context the per-Ractor CONTEXT_ID" do
      expect(described_class.context_id).to eq(described_class::CONTEXT_ID)
    end

    it "gives an explicit Context a register of its own" do
      context = Unitsml::Context.new

      register = Unitsml::Context.with(context) { described_class.context }

      expect(register.id).not_to eq(described_class::CONTEXT_ID)
      expect(register).to equal(context.lutaml_context)
      expect(Unitsml::Context.with(context) { described_class.context })
        .to equal(register)
    end

    it "never hands one explicit Context the register another built" do
      first = Unitsml::Context.new
      second = Unitsml::Context.new

      first_register = Unitsml::Context.with(first) { described_class.context }
      second_register = Unitsml::Context.with(second) { described_class.context }

      expect(first_register).not_to be(second_register)
      expect(first_register.id).not_to eq(second_register.id)
    end

    it "keeps a model registered in one Context out of another's register" do
      model = Class.new(Unitsdb::Unit)
      source = registered_register(Unitsml::Context.new, model,
                                   force_populate: true)
      other = explicit_register

      expect(substituted_types(source)).to include(model)
      expect(substituted_types(other)).not_to include(model)
    end

    it "rebuilds the register after a model is registered" do
      context = Unitsml::Context.new
      Unitsml::Context.with(context) { described_class.context }
      model = Class.new(Unitsdb::Unit)

      register = registered_register(context, model)

      expect(substituted_types(register)).to include(model)
    end
  end

  describe ".unitsdb_model_subclass?" do
    it "returns true for a Unitsdb::* subclass" do
      expect(described_class.unitsdb_model_subclass?(Class.new(Unitsdb::Unit)))
        .to be(true)
    end

    it "returns false for a plain Ruby class" do
      expect(described_class.unitsdb_model_subclass?(Class.new(Object)))
        .to be(false)
    end

    it "returns false for a non-class" do
      expect(described_class.unitsdb_model_subclass?(Object.new))
        .to be(false)
    end
  end
end
