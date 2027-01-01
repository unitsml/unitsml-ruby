# frozen_string_literal: true

RSpec.describe Unitsml::Formula do
  {
    "prime_min" => ["u:minute", "'", "′"],
    "'_min" => ["u:minute", "'", "′"],
    "dprime_s" => ["u:second", '"', "″"],
    '"_s' => ["u:second", '"', "″"],
  }.each do |token, (unit_id, ascii, unicode)|
    it "parses #{token} as the #{unit_id} compatibility symbol" do
      formula = Unitsml.parse(token)

      expect(formula.norm_text).to eq(token)
      expect(formula.to_asciimath).to eq(ascii)
      expect(formula.to_unicode).to eq(unicode)
    end
  end
end
