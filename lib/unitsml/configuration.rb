# frozen_string_literal: true

require "unitsdb"

module Unitsml
  module Configuration
    CONTEXT_ID = Context::DEFAULT_CONFIGURATION_CONTEXT_ID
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

    # The register context id of the current Unitsml Context: the per-Ractor
    # +unitsml_ruby+ id for an ambient Context, a private derived id for an
    # explicitly constructed one.
    def context_id
      Context.current.configuration_context_id
    end

    def main_ractor?
      RactorSupport.main_ractor?
    end

    def lutaml_register_id
      main_ractor? ? context.id : :default
    end

    # The Lutaml context carrying the current Unitsml Context's model
    # register, keyed per Unitsml Context.
    #
    # An ambient Context shares the per-Ractor register of its Ractor's other
    # ambient Contexts, as before. An explicit Context owns its register by
    # identity: the id lookup must hand back the context this Context built,
    # so a register built from another Context's model registry — including
    # one under a recycled id — is replaced rather than adopted.
    def context(force_populate: false)
      owner = Context.current
      existing = ::Unitsdb::Config.find_context(owner.configuration_context_id)
      if existing && !force_populate
        return existing if owner.default?
        return existing if existing.equal?(owner.lutaml_context)
      end

      build_context
    end

    def register_model(klass, id:)
      unless unitsdb_model_subclass?(klass)
        raise Unitsml::Errors::InvalidModelError, klass
      end

      # A registered model is a new substitution, so an explicit Context's
      # register — recognized by identity — is rebuilt on its next use. The
      # ambient register is shared per Ractor and keeps the models it was
      # built with.
      Context.current.lutaml_context = nil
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

      owner = Context.current
      owner.lutaml_context = ::Unitsdb::Config.populate_context(
        id: owner.configuration_context_id,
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
