# frozen_string_literal: true

module Unitsml
  class Extender
    include MathmlHelper

    attr_accessor :symbol

    def initialize(symbol)
      @symbol = symbol
    end

    def ==(other)
      self.class == other.class &&
        symbol == other&.symbol
    end

    def to_mathml(options = {})
      rspace = "thickmathspace" if options[:multiplier] == :space
      extender = multiplier(options[:multiplier] || "⋅", unicode: true)
      {
        method_name: :mo,
        value: mml_v4_new(:mo, value: extender, rspace: rspace),
      }
    end

    def to_latex(options = {})
      multiplier(options[:multiplier] || "\\cdot ")
    end

    def to_asciimath(options = {})
      multiplier(options[:multiplier] || symbol)
    end

    def to_html(options = {})
      multiplier(options[:multiplier] || "⋅", unicode: true, html: true)
    end

    def to_unicode(options = {})
      extender = options[:multiplier] || unicode_extender
      multiplier(extender)
    end

    private

    def multiplier(extender, unicode: false, html: false)
      case extender
      when :space
        space_extender(html, unicode)
      when :nospace
        unicode ? "&#x2062;" : ""
      else
        unicode ? Utility.string_to_html_entity(extender) : extender
      end
    end

    def space_extender(html, unicode)
      return "&#xa0;" if html

      unicode ? "&#x2062;" : " "
    end

    def unicode_extender
      symbol == "*" ? "·" : symbol
    end
  end
end
