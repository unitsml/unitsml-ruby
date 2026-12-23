# frozen_string_literal: true

require "lutaml/model"
require "mml"

module Unitsml
  module_function

  autoload :Compose, "unitsml/compose"
  autoload :Context, "unitsml/context"
  autoload :Dimension, "unitsml/dimension"
  autoload :Configuration, "unitsml/configuration"
  autoload :Errors, "unitsml/errors"
  autoload :Extender, "unitsml/extender"
  autoload :Fenced, "unitsml/fenced"
  autoload :FencedNumeric, "unitsml/fenced_numeric"
  autoload :Formula, "unitsml/formula"
  autoload :Global, "unitsml/global"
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
  autoload :RactorSupport, "unitsml/ractor_support"
  autoload :Sqrt, "unitsml/sqrt"
  autoload :Unit, "unitsml/unit"
  autoload :Unitsdb, "unitsml/unitsdb"
  autoload :Utility, "unitsml/utility"
  autoload :VERSION, "unitsml/version"
  autoload :Quantity, "unitsml/quantity"
  autoload :QuantityKind, "unitsml/quantity_kind"
  autoload :Conversion, "unitsml/conversion"
  autoload :Xml, "unitsml/xml"

  # Prepends the Lutaml default-method shim now, before any model class is
  # compiled; also triggers the RactorSupport autoload.
  RactorSupport.install!

  # Define the Context and Global classes before worker Ractors start: a
  # worker Ractor cannot define a class inside a module the main Ractor made.
  Context.current
  Global.name

  def context
    Context.current
  end

  def parse(string, context: nil)
    Context.with(context) { Parser.new(string).parse }
  end

  def compose(units: nil, dimensions: nil,
              quantity: nil, name: nil, multiplier: nil, context: nil)
    Context.with(context) do
      Unitsml::Compose::Composite.new(
        units: units, dimensions: dimensions,
        quantity: quantity, name: name, multiplier: multiplier
      ).to_formula
    end
  end
end
