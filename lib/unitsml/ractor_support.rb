# frozen_string_literal: true

module Unitsml
  # Single place for the gem's Ractor knowledge:
  #
  # * `main_ractor?` / `worker_ractor?` replace the repeated
  #   `defined?(Ractor) && Ractor.current == Ractor.main` checks.
  # * `cache_fetch` / `cache_read` / `cache_write` / `cache_delete` back
  #   every per-thread cache slot (parser artifact, UnitsDB database,
  #   localization corpus, conversion memo, ...). `Thread.current[]` is
  #   fiber-local, so a Fiber inside a worker Ractor rebuilt the artifact and
  #   database on every Fiber; thread variables are thread-local like the
  #   old slots (keeping the same thread isolation) but shared by all Fibers
  #   of the thread. Opal's Thread has no thread variables, so it falls back
  #   to the fiber-local slot there.
  # * `LutamlDefaultsCompat` is the Ruby 4.1 Lutaml default-method shim,
  #   prepended once from the main Ractor by `install!`. unitsdb-ruby carries
  #   the same shim for its own load path; this copy is needed while the
  #   released unitsdb gem does not provide it.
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

      def self.prewarm(klass)
        return unless RactorSupport.main_ractor?
        return unless klass.is_a?(Class) &&
          klass <= ::Lutaml::Model::Serializable

        klass.compiled_state_defaults_name!(:default)
        klass.sparse_state_defaults_name!(:default)
        klass.walk_state_defaults_name!(:default)
      end
    end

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

    def prewarm(klass)
      LutamlDefaultsCompat.prewarm(klass)
    end

    def cache_read(slot)
      thread = Thread.current
      if thread.respond_to?(:thread_variable_get)
        thread.thread_variable_get(slot)
      else
        thread[slot]
      end
    end

    def cache_write(slot, value)
      thread = Thread.current
      if thread.respond_to?(:thread_variable_set)
        thread.thread_variable_set(slot, value)
      else
        thread[slot] = value
      end
    end

    def cache_delete(slot)
      cache_write(slot, nil)
    end

    def cache_fetch(slot)
      value = cache_read(slot)
      return value unless value.nil?

      value = yield
      cache_write(slot, value)
      value
    end
  end
end
