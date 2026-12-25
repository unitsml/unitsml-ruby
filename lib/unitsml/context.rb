# frozen_string_literal: true

module Unitsml
  # The mutable per-run state of UnitsML.
  #
  # Global read-only content is shared across Ractors: frozen constants and
  # paths, Lutaml model classes, immutable data. This object is the other
  # side of that line — the parser artifact, the UnitsDB database and its
  # collections, the localization corpus and formatter, the conversion
  # register and memo, and the configuration registry are mutable
  # per-run/state and stay inside a Context.
  #
  # One Context belongs to one thread (and therefore one Ractor) and is
  # shared by every Fiber of that thread; `.current` creates it lazily and it
  # must never be passed across a Ractor boundary.
  class Context
    SLOT = :__unitsml_context__

    # The Lutaml register context id shared by the ambient Contexts of one
    # Ractor (see #configuration_context_id).
    DEFAULT_CONFIGURATION_CONTEXT_ID = :unitsml_ruby

    class << self
      # The current thread's Context, created on first use.
      def current
        context = RactorSupport.thread_variable_read(SLOT)
        return context if context

        RactorSupport.thread_variable_write(SLOT, new(default: true))
      end

      # Forgets the current thread's Context. Tests and explicit resets use
      # this; production code uses the area-specific resetters instead.
      def reset
        RactorSupport.thread_variable_write(SLOT, nil)
      end

      # Runs the block with +context+ as the current Context; a nil context
      # keeps the current one. Explicit contexts let callers isolate state
      # (tests, multiple configurations in one process).
      def with(context)
        return yield if context.nil?
        unless context.is_a?(self)
          raise ArgumentError,
                "expected a Unitsml::Context, got #{context.class}"
        end

        previous = RactorSupport.thread_variable_read(SLOT)
        begin
          RactorSupport.thread_variable_write(SLOT, context)
          yield context
        ensure
          RactorSupport.thread_variable_write(SLOT, previous)
        end
      end
    end

    # +default:+ is set only by .current: the Context a thread (and
    # therefore a Ractor) resolves to without an explicit one.
    def initialize(default: false)
      @default = default
    end

    # True for the ambient Context a thread resolves to through .current;
    # false for one a caller constructed explicitly.
    def default?
      @default
    end

    # The id of the Lutaml register context this Context's model registry is
    # materialized under (`Configuration.context`).
    #
    # The ambient Contexts of one Ractor share the per-Ractor
    # +unitsml_ruby+ id, so a process keeps one register per Ractor. An
    # explicitly constructed Context derives its own id from its identity:
    # two explicit Contexts therefore never share mutable Lutaml state — the
    # model substitutions declared in one, or the UnitsDB database built
    # through them (unitsml-ruby#166).
    def configuration_context_id
      return DEFAULT_CONFIGURATION_CONTEXT_ID if default?

      @configuration_context_id ||=
        :"#{DEFAULT_CONFIGURATION_CONTEXT_ID}_#{object_id}"
    end

    # The Lutaml context built from #configuration_registry by
    # `Configuration.context`, or nil until it is built. A Context owns it by
    # identity and never adopts a register another Context built.
    attr_accessor :lutaml_context

    # A Context is the per-Ractor mutable state behind every domain object,
    # and a deep freeze reaches the UnitsDB records its caches hold. Refuse
    # `Ractor.make_shareable(formula)` (which walks the graph and calls
    # #freeze) with a clear error instead of freezing shared state
    # (unitsml-ruby#167).
    def freeze
      raise Errors::ShareableContextError
    end

    # The asciiunits PARG artifact. A parsed artifact cannot be shared
    # between Ractors, so it is loaded once per Context.
    def artifact
      @artifact ||= Parser.load_artifact
    end

    # The cached UnitsDB database and collection wrappers.
    def unitsdb_cache
      @unitsdb_cache ||= {}
    end

    # Drops the UnitsDB database and every collection built from it.
    def reset_unitsdb_cache
      @unitsdb_cache = nil
    end

    # The unitsdb-locale gem's sealed conformance corpus.
    def localization_corpus
      @localization_corpus ||= UnitsdbLocale::Corpus.load(localization_corpus_dir)
    end

    def localization_corpus_dir
      @localization_corpus_dir ||= begin
        source = UnitsdbLocale::Formatter.instance_method(:format).source_location&.first
        if source
          File.expand_path("../../conformance", File.dirname(source))
        else
          File.join(
            Gem::Specification.find_by_name("unitsdb-locale").gem_dir,
            "conformance",
          )
        end
      end
    end

    def localization_formatter
      @localization_formatter ||= UnitsdbLocale::Formatter.new(localization_corpus)
    end

    # The caller's plural-category provider (a callable).
    attr_accessor :plural_source

    # The active conversion register (see Conversion.with_register).
    attr_accessor :conversion_register

    # Memoized conversion results; keys include the database object id, so a
    # reloaded database never sees stale values.
    def conversion_memo
      @conversion_memo ||= {}
    end

    # UnitsDB model substitutions registered for the UnitsML context.
    def configuration_registry
      @configuration_registry ||= {}
    end

    # Re-entrancy guard for Configuration.ensure_models_registered!.
    attr_accessor :configuration_bootstrapping
  end
end
