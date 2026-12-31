# frozen_string_literal: true

module Unitsml
  module Errors
    autoload :BaseError, "unitsml/errors/base_error"
    autoload :ConversionError, "unitsml/errors/quantity_errors"
    autoload :EmptyCompositionError, "unitsml/errors/empty_composition_error"
    autoload :InvalidModelError, "unitsml/errors/invalid_model_error"
    autoload :InvalidNumberMultSignError,
             "unitsml/errors/invalid_number_mult_sign_error"
    autoload :InexactPowerError, "unitsml/errors/quantity_errors"
    autoload :InvalidPowerError, "unitsml/errors/invalid_power_error"
    autoload :InvalidUnitEntryError, "unitsml/errors/invalid_unit_entry_error"
    autoload :MisplacedExtenderError,
             "unitsml/errors/misplaced_extender_error"
    autoload :MixedTermsError, "unitsml/errors/mixed_terms_error"
    autoload :PlurimathLoadError, "unitsml/errors/plurimath_load_error"
    autoload :PargLoadError, "unitsml/errors/parg_load_error"
    autoload :ParseError, "unitsml/errors/parse_error"
    autoload :PrefixAttachmentError,
             "unitsml/errors/prefix_attachment_error"
    autoload :QuantityOperationError, "unitsml/errors/quantity_errors"
    autoload :DimensionMismatchError, "unitsml/errors/quantity_errors"
    autoload :ScaleOperationError, "unitsml/errors/quantity_errors"
    autoload :IndeterminateResultError, "unitsml/errors/quantity_errors"
    autoload :QuantityKindMismatchError, "unitsml/errors/quantity_errors"
    autoload :UnknownQuantityKindError, "unitsml/errors/quantity_errors"
    autoload :PrimaryQuantityError, "unitsml/errors/quantity_errors"
    autoload :InvalidUnitRegisterError, "unitsml/errors/quantity_errors"
    autoload :UnknownDimensionError, "unitsml/errors/unknown_dimension_error"
    autoload :UnknownPrefixError, "unitsml/errors/unknown_prefix_error"
    autoload :ShareableContextError,
             "unitsml/errors/shareable_context_error"
    autoload :UnknownUnitError, "unitsml/errors/unknown_unit_error"
    autoload :UcumError, "unitsml/errors/ucum_error"
    autoload :UnsafeXmlAdapterError,
             "unitsml/errors/unsafe_xml_adapter_error"
  end
end
