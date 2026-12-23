# frozen_string_literal: true

# Ruby 3.x exposes Ractor#take; Ruby 4 renames it to Ractor#value.
def ractor_value(ractor)
  Ractor.method_defined?(:value) ? ractor.value : ractor.take
end

def skip_unsupported_worker_ractor!
  skip "Ractor is required" unless defined?(Ractor) &&
    Ractor.respond_to?(:new)
  return unless RUBY_PLATFORM.include?("darwin") &&
    RUBY_VERSION.start_with?("3.")

  skip "Worker Ractor tests hang on macOS Ruby 3.4"
end
