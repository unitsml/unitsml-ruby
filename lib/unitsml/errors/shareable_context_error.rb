# frozen_string_literal: true

module Unitsml
  module Errors
    # Raised when a Ractor-shareable freeze reaches a Unitsml::Context
    # (unitsml-ruby#167). A Formula, Unit, Prefix, Dimension or Quantity
    # carries the Context that owns it, and a Context holds per-Ractor
    # mutable state (the UnitsDB cache, render and conversion registers), so
    # `Ractor.make_shareable(formula)` would freeze records shared with the
    # main Ractor. Hand a worker a rendered String or the unit expression.
    class ShareableContextError < BaseError
      def initialize
        super("A Unitsml::Context is per-Ractor state and cannot be made " \
              "shareable; a Formula, Unit or Quantity carries its owning " \
              "Context. Pass a rendered String or the unit expression to " \
              "the Ractor instead of the parsed object.")
      end
    end
  end
end
