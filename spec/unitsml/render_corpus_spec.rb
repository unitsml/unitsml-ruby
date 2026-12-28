# frozen_string_literal: true

# rubocop:disable RSpec/DescribeClass, RSpec/LeakyLocalVariable, RSpec/BeforeAfterAll, Layout/LineLength, RSpec/ExampleLength

require "canon/rspec_matchers"

# Replays the shared unitsml render corpus
# (github.com/unitsml/unitsml-testsuite, corpora/renders) — the same
# oracle unitsml-ts replays. Point CORPUS_DIR at a checkout of the
# testsuite repository; the CI workflow does this automatically.
# Generation 6 (corpora/renders/v6) restores the unitsml(degK) case after
# degK was reinstated as a compatibility symbol on kelvin; generation 5
# removes that case; generation 4 (corpora/renders/v4) corrects the
# unitsml(rad) primary quantity dimension; generation 3 adds plurimath#644
# slice 1's spacing-law vectors; generation 2 adds the mathml, latex, html
# and unicode renders; the newest present generation is preferred,
# generation 1 stays the fallback.
RSpec.describe "unitsml-testsuite render corpus" do
  corpus_dir = ENV.fetch("CORPUS_DIR", nil)
  corpus_v9 = corpus_dir && File.join(corpus_dir, "v9", "expected-renders.json")
  corpus_v8 = corpus_dir && File.join(corpus_dir, "v8", "expected-renders.json")
  corpus_v7 = corpus_dir && File.join(corpus_dir, "v7", "expected-renders.json")
  corpus_v6 = corpus_dir && File.join(corpus_dir, "v6", "expected-renders.json")
  corpus_v5 = corpus_dir && File.join(corpus_dir, "v5", "expected-renders.json")
  corpus_v4 = corpus_dir && File.join(corpus_dir, "v4", "expected-renders.json")
  corpus_v3 = corpus_dir && File.join(corpus_dir, "v3", "expected-renders.json")
  corpus_v2 = corpus_dir && File.join(corpus_dir, "v2", "expected-renders.json")
  corpus_v1 = corpus_dir && File.join(corpus_dir, "expected-renders.json")
  corpus_file = [corpus_v9, corpus_v8, corpus_v7, corpus_v6, corpus_v5, corpus_v4, corpus_v3, corpus_v2, corpus_v1].compact.find { |path| File.exist?(path) }

  before(:all) do
    unless corpus_file
      skip "CORPUS_DIR not set — clone unitsml/unitsml-testsuite and point " \
           "CORPUS_DIR at corpora/renders to enable the shared replay"
    end
    skip "no corpus at #{corpus_file}" unless corpus_file && File.exist?(corpus_file)
  end

  it "matches the frozen renders for every corpus case" do
    skip "CORPUS_DIR not set" unless corpus_file && File.exist?(corpus_file)

    corpus = JSON.parse(File.read(corpus_file))
    failures = []
    corpus.fetch("cases").each do |case_entry|
      input = case_entry.fetch("input")
      case case_entry.fetch("kind")
      when "ruby_error"
        next
      when "render"
        expected = case_entry.fetch("renders")
        formula = Unitsml::Parser.new(input).parse
        begin
          expect(formula.norm_text).to eq(expected.fetch("norm_text"))
          expect(formula.to_asciimath).to eq(expected.fetch("asciimath"))
          expect(formula.to_xml)
            .to be_xml_equivalent_to(expected.fetch("xml"))
          expect(formula.to_mathml)
            .to be_xml_equivalent_to(expected.fetch("mathml")) if expected.key?("mathml")
          expect(formula.to_html)
            .to be_xml_equivalent_to(expected.fetch("html")) if expected.key?("html")
          expect(formula.to_latex).to eq(expected.fetch("latex")) if expected.key?("latex")
          expect(formula.to_unicode).to eq(expected.fetch("unicode")) if expected.key?("unicode")
        rescue RSpec::Expectations::ExpectationNotMetError => e
          failures << "#{input.inspect}: #{e.message.lines.first&.strip}"
        end
      else
        failures << "#{input.inspect}: unknown kind #{case_entry['kind'].inspect}"
      end
    end

    expect(failures).to eq([])
  end
end
