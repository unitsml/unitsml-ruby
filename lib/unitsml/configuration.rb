# frozen_string_literal: true

require "unitsdb"

module Unitsml
  module Configuration
    CONTEXT_ID = :unitsml_ruby
    REGISTRY_SLOT = :__unitsml_configuration_registry__
    BOOTSTRAP_SLOT = :__unitsml_configuration_bootstrapping__
    MODEL_CONSTANTS = %i[
      Database Dimension DimensionDetails Dimensions PrefixReference Prefixes
      Quantities Unit Units
    ].freeze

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

      registered_models[id.to_sym] = klass
      RactorSupport.prewarm(klass)
    end

    def registered_models
      RactorSupport.cache_fetch(REGISTRY_SLOT) { {} }
    end

    def ensure_models_registered!
      return if RactorSupport.cache_read(BOOTSTRAP_SLOT)

      RactorSupport.cache_write(BOOTSTRAP_SLOT, true)
      MODEL_CONSTANTS.each { |name| Unitsml::Unitsdb.const_get(name) }
    ensure
      RactorSupport.cache_write(BOOTSTRAP_SLOT, false)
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
