# frozen_string_literal: true

module Unitsml
  # Main-Ractor warmup for the gem's global read-only content.
  #
  # Lutaml compiles a model's deserialization seeds, content scanner and XML
  # transform seeds lazily, on first use. Ruby 4.1 forbids class_eval and
  # define_method from a worker Ractor on a class the main Ractor created
  # (lutaml/lutaml#1853), so a worker that reaches a model class the main
  # Ractor never used tries to compile that state itself and fails — the cold
  # worker MathML/XML failure of unitsml/unitsml-ruby#162. Where the class is
  # worker-owned the compilation succeeds, but every cold worker repeats it
  # under the VM lock, which is the concurrent cold-worker stall of
  # unitsml/unitsml-ruby#164.
  #
  # This module is the main-Ractor side of that contract, in two parts:
  #
  # * `warm_model_state!` publishes the compiled state of every model class
  #   the gem reaches — global read-only content, read by every Ractor.
  # * `warm_worker_engines!` runs, once in the main Ractor, the engines a
  #   worker reaches through code the main Ractor never runs, so the requires
  #   and the engine's own lazy state are not the first worker's.
  #
  # Nothing mutable is published: per-run state stays inside Unitsml::Context
  # and every Ractor builds its own.
  #
  # Call `Unitsml.warm_for_ractors!` before spawning workers that may reach a
  # model the main Ractor has not used yet.
  module RactorWarmup
    # A worker Ractor resolves UnitsML and UnitsDB models on the :default
    # register (Unitsml::Configuration.lutaml_register_id answers the unitsml
    # context id only in the main Ractor), so :default is the register whose
    # compiled state a worker reads. The unitsml context id is published too:
    # it is the register the main Ractor resolves those models on.
    MODEL_REGISTER = :default

    MODEL_REGISTERS = [
      MODEL_REGISTER,
      Unitsml::Configuration::CONTEXT_ID,
    ].freeze

    # The expression the engine warmup parses: one unit, one prefix, so every
    # collection the database wrappers build is touched.
    WARMUP_EXPRESSION = "unitsml(kg*m/s^2)"

    module_function

    # Warms everything a worker Ractor reads. Idempotent.
    #
    # +plurimath+ also loads the engine behind Formula#to_plurimath, whose
    # load is expensive and only needed by callers that render Plurimath from
    # a worker.
    #
    # A no-op outside the main Ractor, where there is nothing this module may
    # publish.
    def warm!(plurimath: false)
      return unless RactorSupport.main_ractor?

      warm_model_state!
      warm_worker_engines!
      warm_plurimath_engine! if plurimath
      nil
    end

    # Publishes the compiled state of every model class the gem reaches, and
    # resolves every Unitsml autoload so no worker takes the VM lock for a
    # require.
    def warm_model_state!
      warm_autoloads!
      warm_unitsdb_models!
      warm_unitsml_models!
      warm_mml_v4_models!
    end

    # Resolves every Unitsml autoload before a worker can. Reaching
    # Unitsml::Unitsdb is also what loads the unitsdb gem, so this runs before
    # the UnitsDB models are published.
    def warm_autoloads!
      resolve_autoloads!(Unitsml)
    end

    # The upstream UnitsDB models plus the UnitsML subclasses configured over
    # them: the subclasses are what a worker instantiates, and their state
    # compiles on the superclass Lutaml made, which a worker may not modify.
    def warm_unitsdb_models!
      ::Unitsdb.eager_load_models!
      publish!(unitsdb_model_classes + unitsml_unitsdb_classes, MODEL_REGISTERS)
    end

    # The UnitsML schema models a worker builds while rendering UnitsML XML.
    def warm_unitsml_models!
      publish!(unitsml_model_classes + unitsml_unitsdb_classes, MODEL_REGISTERS)
    end

    # The MathML element classes. They compile on their own version register
    # and never on :default — Unitsml::MathmlHelper renders through
    # Mml::V4::Configuration's context, whatever register the caller passed.
    def warm_mml_v4_models!
      ::Mml::V4.register_models!
      publish!(mml_v4_classes, [::Mml::V4::Configuration.context_id])
    end

    # Runs, once in the main Ractor, the paths a worker takes through different
    # code than the main Ractor does:
    #
    # * the XML engine behind UnitsML XML and MathML, whose adapters and
    #   transforms autoload on first document;
    # * the pure-Ruby Parsanol engine — Parser#parse_tree selects it outside
    #   the main Ractor, so a main-Ractor parse loads the native one instead;
    # * Lutaml's own worker fallbacks, which the main Ractor answers from
    #   compiled class state and never loads.
    #
    # The render also loads the main Ractor's own database, which publishes
    # the raw dataset a worker reuses instead of reading UnitsDB again.
    def warm_worker_engines!
      formula = Unitsml.parse(WARMUP_EXPRESSION)
      formula.to_xml
      formula.to_mathml
      warm_parser_engine!
      warm_lutaml_worker_fallbacks!
    end

    def warm_parser_engine!
      Unitsml::Parser.artifact.parse("expression", "m", mode: :ruby)
      nil
    end

    # Lutaml interprets its key-value rules in a worker instead of running the
    # compiled class state, and its XML worker fallbacks reach autoloads the
    # main Ractor never loads. Resolving them by name, when the gem declares
    # them, keeps the rest of the gem's autoload surface out of the warmup.
    # Lutaml 0.12.84's XML plan lane leaves the builder, decision engine and
    # declaration plan nodes to the worker; Moxml resolves attribute prefixes
    # through its AttributeResolver there.
    LUTAML_MODEL_WORKER_FALLBACKS = %i[
      Services RuleValueExtractor Transform
    ].freeze
    LUTAML_XML_WORKER_FALLBACKS = %i[
      Adapter AdapterElement Builder Decisions DeclarationPlan Transform
    ].freeze
    MOXML_WORKER_FALLBACKS = %i[AttributeResolver].freeze

    def warm_lutaml_worker_fallbacks!
      if defined?(::Lutaml::Model)
        warm_autoloaded_constants!(
          ::Lutaml::Model, LUTAML_MODEL_WORKER_FALLBACKS
        )
      end
      if defined?(::Lutaml::Xml)
        warm_autoloaded_constants!(::Lutaml::Xml, LUTAML_XML_WORKER_FALLBACKS)
      end
      if defined?(::Moxml)
        warm_autoloaded_constants!(::Moxml, MOXML_WORKER_FALLBACKS)
      end
      nil
    end

    # Loads each named constant and resolves the autoloads it declares,
    # without walking unrelated constants of the gem's namespace.
    def warm_autoloaded_constants!(namespace, names)
      names.each do |name|
        next unless namespace.const_defined?(name, false)

        value = namespace.const_get(name, false)
        warm_nested_autoloads!(value) if value.is_a?(Module)
      end
      nil
    end

    def warm_nested_autoloads!(namespace, seen = {})
      return if seen[namespace]

      seen[namespace] = true
      namespace.constants(false).each do |name|
        next unless namespace.autoload?(name)

        value = namespace.const_get(name, false)
        warm_nested_autoloads!(value, seen) if value.is_a?(Module)
      end
      nil
    end

    def warm_plurimath_engine!
      Unitsml.parse(WARMUP_EXPRESSION).to_plurimath
      nil
    end

    def publish!(classes, registers)
      classes.uniq.each do |klass|
        registers.each { |register| RactorSupport.prewarm(klass, register) }
      end
      nil
    end

    def unitsml_model_classes
      model_classes_under(Unitsml::Model) +
        model_classes_under(Unitsml::Model::Units)
    end

    def unitsml_unitsdb_classes
      model_classes_under(Unitsml::Unitsdb)
    end

    def unitsdb_model_classes
      ::Unitsdb::MODELS.filter_map do |name|
        ::Unitsdb.const_get(name, false)
      end.select { |klass| publishable?(klass) }
    end

    def mml_v4_classes
      model_classes_under(::Mml::V4)
    end

    # The model classes a namespace holds, resolved and de-duplicated.
    def model_classes_under(namespace)
      namespace.constants(false).filter_map do |name|
        namespace.const_get(name, false)
      end.uniq.select { |klass| publishable?(klass) }
    end

    def publishable?(klass)
      klass.is_a?(Class) && klass <= ::Lutaml::Model::Serializable
    end

    # Resolves every autoload reachable from +namespace+, recursively, so the
    # requires happen once in the main Ractor instead of once per worker.
    def resolve_autoloads!(namespace, seen = {})
      return if seen[namespace]

      seen[namespace] = true
      namespace.constants(false).each do |name|
        next if name.to_s.start_with?("__init_")

        value = namespace.const_get(name, false)
        resolve_autoloads!(value, seen) if value.is_a?(Module)
      end
      nil
    end
  end
end
