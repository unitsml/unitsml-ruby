# frozen_string_literal: true

# Ruby 3.x exposes Ractor#take; Ruby 4 renames it to Ractor#value.
def ractor_value(ractor)
  Ractor.method_defined?(:value) ? ractor.value : ractor.take
end

def skip_unsupported_worker_ractor!
  skip "Ractor is required" unless defined?(Ractor) &&
    Ractor.respond_to?(:new)
end

# Concurrent worker Ractors and worker-Ractor Fibers hang on the macOS and
# Windows CI runners, across Ruby versions; those are the known OS-specific
# hangs. A single worker Ractor is not one of them, so it runs everywhere
# Ractor exists — otherwise the macOS legs skip every worker behaviour,
# including a cold worker that cannot compile the model state it needs.
def skip_unsupported_concurrent_ractor!
  skip_unsupported_worker_ractor!
  return unless Gem.win_platform? || RUBY_PLATFORM.include?("darwin")

  skip "Concurrent worker Ractors hang on macOS and Windows runners"
end
