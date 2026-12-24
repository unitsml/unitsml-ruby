# frozen_string_literal: true

module Unitsml
  # Worker Ractors can only drive a Ractor-safe XML engine. Moxml resolves
  # to its native leptris adapter when that binding is available and falls
  # back to Nokogiri otherwise; Nokogiri's document methods raise
  # Ractor::UnsafeError from a worker Ractor. The XML parse entry points
  # (`Unitsml::Unit#unit_mathml`, `Unitsml::MathmlHelper.mml_v4_from_xml`)
  # call `guard!` so a worker with the fallback adapter gets a clear
  # Unitsml error instead of the raw Ractor error.
  module RactorXml
    # Adapters that can parse XML from a worker Ractor. Only the native
    # leptris binding is: the C-extension adapters (nokogiri, ox, libxml)
    # call native methods Ruby marks Ractor-unsafe.
    RACTOR_SAFE_ADAPTERS = %i[leptris].freeze

    module_function

    # Raises Errors::UnsafeXmlAdapterError when called from a worker Ractor
    # whose Moxml adapter is not Ractor-safe. No-op in the main Ractor,
    # where every adapter is allowed.
    def guard!(operation)
      return unless RactorSupport.worker_ractor?

      adapter = adapter_name
      return if RACTOR_SAFE_ADAPTERS.include?(adapter)

      raise Errors::UnsafeXmlAdapterError.new(
        adapter: adapter,
        operation: operation,
      )
    end

    # The adapter Moxml resolved for this Ractor (main and worker resolve
    # independently; a worker with unusable leptris reports the fallback).
    def adapter_name
      ::Moxml::Config.default.adapter_name
    end
  end
end
