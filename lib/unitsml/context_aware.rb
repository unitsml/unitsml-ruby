# frozen_string_literal: true

module Unitsml
  # Carries the Context that owns a domain object (unitsml-ruby#166).
  #
  # A Formula, Unit, Prefix, Dimension or Quantity is created inside a
  # Context — the thread's ambient one, or an explicit `context:` — and it
  # keeps resolving against that owning Context for the rest of its life:
  # UnitsDB lookups, render registers and conversion registers all run inside
  # `within_own_context`, never against whichever Context happens to be
  # current when a method is called. `Unitsml.parse(text, context: ctx)`
  # therefore keeps working after the block that scoped the parse.
  #
  # Ownership is an identity, not a value: it is not part of `==` (the same
  # unit parsed under two Contexts is the same unit), and an object graph
  # carrying a Context can be moved across a Ractor boundary but never
  # shared — the Context is per-Ractor mutable state.
  module ContextAware
    # The Context this object resolves against.
    attr_reader :context

    private

    # Captures the owning Context: an explicit `context:` argument, else the
    # Context that is current at construction. Called from #initialize,
    # before anything is resolved.
    def own_context(context)
      @context = context || Context.current
    end

    # Runs the block against the owning Context.
    def within_own_context(&block)
      Context.with(@context, &block)
    end
  end
end
