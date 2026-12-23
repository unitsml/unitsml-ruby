# frozen_string_literal: true

require "unitsdb"

module Unitsml
  module Configuration
    CONTEXT_ID = :unitsml_ruby
    # Frozen declarations of the UnitsML model subclasses. Kept in the Context
    # registry as derived caches built from these declarations on demand —
    # no model file mutates a global registry at load time.
    MODEL_DECLARATIONS = {
      database: :Database,
      dimension: :Dimension,
      dimension_details: :DimensionDetails,
      dimensions: :Dimensions,
      prefix_reference: :PrefixReference,
      prefixes: :Prefixes,
      quantities: :Quantities,
      unit: :Unit,
      units: :Units,
    }.freeze
    MODEL_CONSTANTS = MODEL_DECLARATIONS.values.freeze

    module_function

    def context_id
      CONTEXT_ID
    end

    def main_ractor?
      RactorSupport.main_ractor?
    end

    def lutaml_register_id
      main_ractor? ? context.id : :default
    end

    def context(force_populate: false)
      existing = ::Unitsdb::Config.find_context(context_id)
      return existing if existing && !force_populate

      build_context
    end

    def register_model(klass, id:)
      unless unitsdb_model_subclass?(klass)
        raise Unitsml::Errors::InvalidModelError, klass
      end

      Context.current.configuration_registry[id.to_sym] = klass
      RactorSupport.prewarm(klass)
    end

    def registered_models
      registry = Context.current.configuration_registry
      MODEL_DECLARATIONS.each do |id, name|
        registry[id] ||= begin
          klass = Unitsml::Unitsdb.const_get(name)
          RactorSupport.prewarm(klass)
          klass
        end
      end
      registry
    end

    def ensure_models_registered!
      context = Context.current
      return if context.configuration_bootstrapping

      context.configuration_bootstrapping = true
      registered_models
    ensure
      context.configuration_bootstrapping = false
    end

    def build_context
      ::Unitsdb::Config.context # ensure unitsdb context exists
      ensure_models_registered!

      substitutions = registered_models.each_value.map do |klass|
        { from_type: klass.superclass, to_type: klass }
      end

      ::Unitsdb::Config.populate_context(
        id: context_id,
        fallback_to: [::Unitsdb::Config.context_id],
        substitutions: substitutions,
      )
    end

    def unitsdb_model_subclass?(klass)
      return false unless klass.is_a?(Class)

      parent = klass.superclass
      return false if parent.nil? || parent == Object

      parent.name&.start_with?("Unitsdb::")
    end
  end
end
