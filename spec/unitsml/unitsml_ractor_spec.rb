# frozen_string_literal: true

require "spec_helper"

RSpec.describe Unitsml do
  context "with worker Ractors" do
    before do
      skip "Ractor is required" unless defined?(Ractor) &&
        Ractor.respond_to?(:new)
    end

    def ractor_value(ractor)
      ractor.respond_to?(:value) ? ractor.value : ractor.take
    end

    def render_in_ractor(input)
      Ractor.new(input) do |text|
        formula = Unitsml.parse(text)
        [
          formula.to_latex,
          formula.to_mathml,
          formula.to_xml,
          formula.to_html,
          formula.to_asciimath,
          formula.to_unicode,
        ]
      end
    end

    def rendered_in_main(input)
      formula = Unitsml.parse(input)
      [
        formula.to_latex,
        formula.to_mathml,
        formula.to_xml,
        formula.to_html,
        formula.to_asciimath,
        formula.to_unicode,
      ]
    end

    def converted_in_ractor(position)
      Ractor.new(position) do |index|
        quantity = Unitsml::Quantity.new(
          value: index + 1,
          unit_expression: "km",
        )
        converted = quantity.convert_to("m")
        [converted.value.to_s, converted.formula.norm_text]
      end
    end

    def localized_in_ractor(position)
      Ractor.new(position) do |index|
        formula = Unitsml.parse("unitsml(cm)")
        Unitsml::Localization.format(
          formula,
          number: (index + 2).to_s,
          plural_category: :other,
          locale: "en",
          width: :long,
        )
      end
    end

    def memoized_in_ractor(position)
      Ractor.new(position) do |index|
        quantity = Unitsml::Quantity.new(value: 1, unit_expression: "mi")
        first = quantity.convert_to("m").value.to_s
        Unitsml::Unitsdb.reset_caches
        second = quantity.convert_to("m").value.to_s
        [index, first, second]
      end
    end

    def render_inputs
      ["unitsml(km)", "unitsml(degC)", "unitsml(kg*m/s^2)", "unitsml(degK)"]
    end

    def memo_results
      Array.new(2) { |index| ractor_value(memoized_in_ractor(index)) }
    end

    # Concurrent Ractors and worker-Ractor Fibers hang or crash on the macOS
    # and Windows CI runners; the Linux legs exercise them.
    def linux_ractor_ci?
      !Gem.win_platform? && !RUBY_PLATFORM.include?("darwin")
    end

    def concurrent_renderer(input)
      Ractor.new(input) do |text|
        formula = Unitsml.parse(text)
        [
          formula.to_latex,
          formula.to_mathml,
          formula.to_xml,
          formula.to_html,
          formula.to_asciimath,
          formula.to_unicode,
        ]
      end
    end

    def fiber_cache_shared_in_ractor
      Ractor.new do
        first = Fiber.new do
          [Unitsml::Parser.artifact, Unitsml::Unitsdb.database]
        end.resume
        second = Fiber.new do
          [Unitsml::Parser.artifact, Unitsml::Unitsdb.database]
        end.resume
        first.zip(second).all? { |left, right| left.equal?(right) }
      end
    end

    it "parses and renders units in worker Ractors" do
      inputs = render_inputs
      results = inputs.map { |input| ractor_value(render_in_ractor(input)) }
      expect(results).to eq(inputs.map { |input| rendered_in_main(input) })
    end

    it "converts quantities exactly in worker Ractors" do
      results = Array.new(4) do |index|
        ractor_value(converted_in_ractor(index))
      end
      expect(results).to eq(
        Array.new(4) { |index| ["#{index + 1}000/1", "m"] },
      )
    end

    it "localizes in worker Ractors without sharing mutable caches" do
      results = Array.new(2) do |index|
        ractor_value(localized_in_ractor(index))
      end
      expect(results).to eq(["2 centimeters", "3 centimeters"])
    end

    it "keeps conversion memoization and cache resets local to each Ractor" do
      expected = Array.new(2) { |i| [i, "201168/125", "201168/125"] }
      expect(memo_results).to eq(expected)
    end

    it "renders concurrently in multiple worker Ractors" do
      skip "Concurrent Ractors are Linux-only in CI" unless linux_ractor_ci?

      inputs = ["unitsml(km)", "unitsml(degC)"]
      ractors = inputs.map { |input| concurrent_renderer(input) }
      results = ractors.map { |ractor| ractor_value(ractor) }
      expect(results).to eq(inputs.map { |input| rendered_in_main(input) })
    end

    it "shares the thread cache across Fibers in a worker Ractor" do
      skip "Worker Ractor Fibers are Linux-only in CI" unless linux_ractor_ci?

      expect(ractor_value(fiber_cache_shared_in_ractor)).to be(true)
    end
  end
end
