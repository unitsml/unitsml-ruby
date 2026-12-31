# frozen_string_literal: true

module Unitsml
  module Errors
    # Raised when a prefix is attached to a unit it cannot take. The SI
    # Brochure (9th ed., 5.2) makes the prefix part of the unit symbol it
    # precedes, forbids compound prefixes, never isolates a prefix, and
    # attaches prefixes to the gram-based mass unit, never to a prefixed
    # symbol (microkilogram is spelled "ug", never "ukg"). A prefix also
    # attaches only to an upright unit symbol, not to an italic symbol.
    class PrefixAttachmentError < Unitsml::Errors::BaseError
      attr_reader :prefix, :unit, :reason

      def initialize(prefix:, unit:, reason: :compound)
        @prefix = prefix
        @unit = unit
        @reason = reason
        super(message_for(reason, prefix, unit))
      end

      private

      def message_for(reason, prefix, unit)
        case reason
        when :unity
          "[unitsml] Cannot attach prefix #{describe(prefix)} to the unit " \
            "#{describe(unit)}: a prefix is never used in isolation and " \
            "never attaches to the symbol 1 (SI Brochure 5.2, 5.4.7)."
        when :non_upright
          "[unitsml] Cannot attach prefix #{describe(prefix)} to the unit " \
            "#{describe(unit)}: its symbol is set in italic, not as an " \
            "upright unit symbol, and a prefix attaches only to unit " \
            "symbols (SI Brochure 5.2)."
        else
          "[unitsml] Cannot attach prefix #{describe(prefix)} to the unit " \
            "#{describe(unit)}: #{describe(unit)} is itself a prefixed " \
            "symbol and compound prefixes are never used (SI Brochure 5.2). " \
            "Attach the prefix to the base unit symbol instead."
        end
      end
    end
  end
end
