# frozen_string_literal: true

module Unitsml
  # Single place for the gem's Ractor knowledge:
  #
  # * `main_ractor?` / `worker_ractor?` replace the repeated
  #   `defined?(Ractor) && Ractor.current == Ractor.main` checks.
  # * `thread_variable_read` / `thread_variable_write` are the storage
  #   primitive behind `Unitsml::Context`: thread-local (so threads and
  #   Ractors never share a value) and shared by every Fiber of the thread,
  #   unlike the fiber-local `Thread.current[]`.
  # * `LutamlDefaultsCompat` is the Ruby 4.1 Lutaml default-method shim,
  #   prepended once from the main Ractor by `install!`, and the per-class
  #   publisher `prewarm` that compiles a model's global read-only state for
  #   a register. unitsdb-ruby carries the same shim for its own load path;
  #   this copy is needed while the released unitsdb gem does not provide it.
  module RactorSupport
    # Ruby 4.1 forbids class_eval on classes created by the main Ractor.
    # Lutaml's per-Ractor default-method caches miss the method the main
    # Ractor already compiled and recompile it; reuse the existing method
    # when present so worker Ractors stay read-only.
    module LutamlDefaultsCompat
      def compiled_state_defaults_name!(register_id)
        method_name = :"__init_state_defaults_#{register_id}"
        return method_name if method_defined?(method_name)

        super
      end

      def sparse_state_defaults_name!(register_id)
        method_name = :"__init_sparse_state_defaults_#{register_id}"
        return method_name if method_defined?(method_name)

        super
      end

      def walk_state_defaults_name!(register_id)
        method_name = :"__init_walk_state_defaults_#{register_id}"
        return method_name if method_defined?(method_name)

        super
      end

      # Compiles the class's global read-only model state for +register+ in
      # the main Ractor. The register is the class's own: MathML V4 elements
      # compile on :mml_v4 and never see a :default seed.
      def self.prewarm(klass, register = :default)
        return unless RactorSupport.main_ractor?
        return unless klass.is_a?(Class) &&
          klass <= ::Lutaml::Model::Serializable

        if RactorSupport::PUBLISH_RACTOR_STATE_SUPPORTED
          klass.publish_ractor_state!(register)
        else
          klass.compiled_state_defaults_name!(register)
          klass.sparse_state_defaults_name!(register)
          klass.walk_state_defaults_name!(register)
        end
        nil
      end
    end

    # Lutaml publishes a model's whole global state (state seeds, content
    # scanner and XML transform seeds) through one entrypoint from 0.12.44;
    # older releases in the supported range only expose the seed compilers.
    PUBLISH_RACTOR_STATE_SUPPORTED =
      ::Lutaml::Model::Serializable.respond_to?(:publish_ractor_state!)

    module_function

    def main_ractor?
      !defined?(Ractor) || Ractor.current == Ractor.main
    end

    def worker_ractor?
      !main_ractor?
    end

    # Must run once in the main Ractor before any model is loaded or
    # compiled; referenced eagerly from unitsml.rb.
    def install!
      ::Lutaml::Model::Serialize::ClassMethods.prepend(LutamlDefaultsCompat)
    end

    def prewarm(klass, register = :default)
      LutamlDefaultsCompat.prewarm(klass, register)
    end

    def thread_variable_read(slot)
      Thread.current.thread_variable_get(slot)
    end

    def thread_variable_write(slot, value)
      Thread.current.thread_variable_set(slot, value)
    end
  end
end
