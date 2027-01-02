# frozen_string_literal: true

require "lutaml/model"
require "mml"
require "unitsml/mathml_node"
require "unitsml/mathml_serializer"

module Unitsml
  module_function

  autoload :CLI, "unitsml/cli"
  autoload :Compose, "unitsml/compose"
  autoload :Context, "unitsml/context"
  autoload :ContextAware, "unitsml/context_aware"
  autoload :Dimension, "unitsml/dimension"
  autoload :Configuration, "unitsml/configuration"
  autoload :Equivalency, "unitsml/equivalency"
  autoload :Errors, "unitsml/errors"
  autoload :Extender, "unitsml/extender"
  autoload :Fenced, "unitsml/fenced"
  autoload :FencedNumeric, "unitsml/fenced_numeric"
  autoload :Formula, "unitsml/formula"
  autoload :Global, "unitsml/global"
  autoload :Localization, "unitsml/localization"
  autoload :Logarithmic, "unitsml/logarithmic"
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
  autoload :RactorWarmup, "unitsml/ractor_warmup"
  autoload :RactorXml, "unitsml/ractor_xml"
  autoload :Sqrt, "unitsml/sqrt"
  autoload :Ucum, "unitsml/ucum"
  autoload :Unit, "unitsml/unit"
  autoload :Unitsdb, "unitsml/unitsdb"
  autoload :Utility, "unitsml/utility"
  autoload :VERSION, "unitsml/version"
  autoload :Quantity, "unitsml/quantity"
  autoload :QuantityKind, "unitsml/quantity_kind"
  autoload :QuantityValue, "unitsml/quantity_value"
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

  # Publishes the gem's global read-only content from the main Ractor so
  # worker Ractors only read it: the MathML V4 element classes, the UnitsML
  # schema models, the UnitsDB models, and the engines a worker reaches
  # through code the main Ractor never runs. A worker cannot compile model
  # state itself on Ruby 4.1, and a worker that resolves an autoload takes the
  # VM lock for the whole require, so call this before spawning workers that
  # may reach a model the main Ractor has not used yet. Idempotent, and a
  # no-op outside the main Ractor.
  #
  # Pass +plurimath:+ to also load the engine behind Formula#to_plurimath.
  def warm_for_ractors!(plurimath: false)
    RactorWarmup.warm!(plurimath: plurimath)
  end

  def parse(string, context: nil)
    Context.with(context) { Parser.new(string).parse }
  end

  # The UCUM code of a parsed formula (unitsml/unitsdb#190), e.g.
  # "kg.m.s-2" for kg*m/s^2.
  def to_ucum(formula, context: nil)
    Context.with(context) { Ucum.to_ucum(formula) }
  end

  # A parsed formula for a UCUM code, e.g. km/h → the km/h formula.
  def from_ucum(code, context: nil)
    Context.with(context) { Ucum.from_ucum(code) }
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
