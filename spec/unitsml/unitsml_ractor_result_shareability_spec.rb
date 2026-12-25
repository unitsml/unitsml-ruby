# frozen_string_literal: true

require "spec_helper"

# A domain object carries the Context that owns it, and a Context is
# per-Ractor mutable state. A worker's result therefore crosses a Ractor
# boundary as a copy; making the object shareable is refused instead of
# freezing the shared UnitsDB records the Context's caches hold
# (unitsml-ruby#167).
RSpec.describe "Unitsml results across Ractor boundaries" do # rubocop:disable RSpec/DescribeClass
  before { skip_unsupported_worker_ractor! }

  let(:expression) { "unitsml(kg*m/s^2)" }

  # Ruby 4.1.0 final wraps a raising #freeze in `Ractor::Error: raised
  # calling #freeze` and keeps the library's error as the cause; 4.1.0
  # previews and 4.0 let the library's error through unchanged.
  def expect_shareable_context_error
    raise_error do |error|
      surfaces = [Ractor::Error, Unitsml::Errors::ShareableContextError]
      expect(surfaces).to include(error.class)
      expect(error.cause || error).to be_a(Unitsml::Errors::ShareableContextError)
    end
  end

  it "hands a worker's result back as a copy that renders like main's" do
    expected = Unitsml.parse(expression).to_xml

    returned = ractor_value(
      Ractor.new(expression) { |text| Unitsml.parse(text) },
    )

    expect(returned).to be_a(Unitsml::Formula)
    expect(returned).not_to be_frozen
    expect(returned.to_xml).to eq(expected)
  end

  it "refuses to make a Formula shareable and leaves the Context unfrozen" do
    expected = Unitsml.parse(expression).to_xml
    formula = Unitsml.parse(expression)

    expect { Ractor.make_shareable(formula) }
      .to expect_shareable_context_error

    # The refusal leaves main able to memoize: a deep freeze of the graph
    # failed the next resolution with "can't modify frozen Hash" on the
    # Context's UnitsDB cache.
    expect(Unitsml::Context.current.unitsdb_cache).not_to be_frozen
    expect(formula.to_xml).to eq(expected)
  end

  it "refuses to make a Quantity or a Context shareable" do
    quantity = Unitsml::Quantity.new(value: 10, unit: expression)

    expect { Ractor.make_shareable(quantity) }
      .to expect_shareable_context_error
    expect { Ractor.make_shareable(Unitsml::Context.new) }
      .to expect_shareable_context_error
  end

  it "still renders a Formula frozen on its own (a shallow freeze)" do
    formula = Unitsml.parse(expression)
    expected = [formula.to_xml, formula.to_mathml]
    formula.freeze

    expect([formula.to_xml, formula.to_mathml]).to eq(expected)
  end
end
