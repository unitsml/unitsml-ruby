# frozen_string_literal: true

# Ruby 3.x exposes Ractor#take; Ruby 4 renames it to Ractor#value.
def ractor_value(ractor)
  Ractor.method_defined?(:value) ? ractor.value : ractor.take
end
