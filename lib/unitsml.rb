# frozen_string_literal: true

require "lutaml/model"
require "mml"

module Unitsml
  # Ruby 4.1 forbids class_eval on classes created by the main Ractor.
  # Lutaml's per-Ractor default-method caches miss the method the main
  # Ractor already compiled and recompile it; reuse the existing method
  # when present so worker Ractors stay read-only.
  module LutamlRactorDefaultsCompat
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
      return unless defined?(Ractor) && Ractor.current == Ractor.main
      return unless klass.is_a?(Class) &&
        klass <= ::Lutaml::Model::Serializable

      klass.compiled_state_defaults_name!(:default)
      klass.sparse_state_defaults_name!(:default)
      klass.walk_state_defaults_name!(:default)
    end
  end

  ::Lutaml::Model::Serialize::ClassMethods.prepend(LutamlRactorDefaultsCompat)

  module_function

  autoload :Compose, "unitsml/compose"
  autoload :Dimension, "unitsml/dimension"
  autoload :Configuration, "unitsml/configuration"
  autoload :Errors, "unitsml/errors"
  autoload :Extender, "unitsml/extender"
  autoload :Fenced, "unitsml/fenced"
  autoload :FencedNumeric, "unitsml/fenced_numeric"
  autoload :Formula, "unitsml/formula"
  autoload :Localization, "unitsml/localization"
  autoload :MathmlHelper, "unitsml/mathml_helper"
  autoload :Model, "unitsml/model"
  autoload :Namespace, "unitsml/namespace"
  autoload :Number, "unitsml/number"
  autoload :Parg, "unitsml/parg"
  autoload :Parser, "unitsml/parser"
  autoload :PowerNumerator, "unitsml/power_numerator"
  autoload :Prefix, "unitsml/prefix"
  autoload :PrefixAdapter, "unitsml/prefix_adapter"
  autoload :Sqrt, "unitsml/sqrt"
  autoload :Unit, "unitsml/unit"
  autoload :Unitsdb, "unitsml/unitsdb"
  autoload :Utility, "unitsml/utility"
  autoload :VERSION, "unitsml/version"
  autoload :Quantity, "unitsml/quantity"
  autoload :QuantityKind, "unitsml/quantity_kind"
  autoload :Conversion, "unitsml/conversion"
  autoload :Xml, "unitsml/xml"

  def parse(string)
    Parser.new(string).parse
  end

  def compose(units: nil, dimensions: nil,
              quantity: nil, name: nil, multiplier: nil)
    Unitsml::Compose::Composite.new(
      units: units, dimensions: dimensions,
      quantity: quantity, name: name, multiplier: multiplier
    ).to_formula
  end
end
