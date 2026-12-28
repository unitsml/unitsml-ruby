# frozen_string_literal: true

module Unitsml
  module Errors
    # A formula no UCUM code can express, or a UCUM code UnitsML cannot
    # read: a term without a UCUM code, a fractional power or a root, an
    # unknown or ambiguous code.
    class UcumError < Unitsml::Errors::BaseError
    end
  end
end
