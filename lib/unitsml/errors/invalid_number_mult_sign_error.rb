# frozen_string_literal: true

module Unitsml
  module Errors
    # Raised when a value's multiplication sign is not the multiplication sign
    # ×. SI Brochure (9th ed.) 5.4.6: "When multiplying the value of
    # quantities either a multiplication sign × or brackets should be used,
    # not a half-high (centred) dot. When multiplying numbers only the
    # multiplication sign × should be used." rhoella carries the same
    # constraint as number_mult_sign: "×".
    class InvalidNumberMultSignError < Unitsml::Errors::BaseError
      attr_reader :value

      def initialize(value:)
        @value = value
        super("[unitsml] Invalid number_mult_sign: #{describe(value)} — " \
              "values of quantities multiply with the multiplication sign " \
              "\"×\" (or brackets), never the half-high dot (SI Brochure " \
              "5.4.6).")
      end
    end
  end
end
