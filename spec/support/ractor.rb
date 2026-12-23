# frozen_string_literal: true

# Ruby 3.x exposes Ractor#take; Ruby 4 renames it to Ractor#value.
def ractor_value(ractor)
  Ractor.method_defined?(:value) ? ractor.value : ractor.take
end

def skip_unsupported_worker_ractor!
  skip "Ractor is required" unless defined?(Ractor) &&
    Ractor.respond_to?(:new)
  # Worker Ractors intermittently hang on the macOS CI runners across Ruby
  # versions; Linux and Windows legs cover them.
  if RUBY_PLATFORM.include?("darwin")
    skip "Worker Ractor tests hang on macOS CI runners"
  end
end
