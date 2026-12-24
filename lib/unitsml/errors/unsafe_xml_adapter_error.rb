# frozen_string_literal: true

module Unitsml
  module Errors
    # Raised when a worker Ractor needs to parse XML/MathML but Moxml is
    # driving an adapter that is not Ractor-safe — most commonly the Nokogiri
    # fallback Moxml uses when the leptris native binding is unavailable.
    # Nokogiri raises Ractor::UnsafeError from a worker Ractor; this error
    # names the adapter and the remedy instead.
    class UnsafeXmlAdapterError < BaseError
      attr_reader :adapter, :operation

      def initialize(adapter:, operation: nil)
        @adapter = adapter
        @operation = operation
        super(build_message)
      end

      private

      def build_message
        <<~MESSAGE
          [unitsml] Error: #{operation_text} in a worker Ractor needs a Ractor-safe XML adapter, but Moxml is using #{adapter_text}.
          [unitsml] Moxml falls back to Nokogiri when the leptris native binding is unavailable, and Nokogiri raises Ractor::UnsafeError in a worker Ractor.
          [unitsml] Install the leptris gem (the Moxml default XML adapter) or render XML/MathML in the main Ractor.
        MESSAGE
      end

      def adapter_text
        adapter ? ":#{adapter}" : "an unknown adapter"
      end

      def operation_text
        return "XML/MathML parsing" unless operation

        operation.to_s
      end
    end
  end
end
