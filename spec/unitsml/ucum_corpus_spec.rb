# frozen_string_literal: true

# rubocop:disable RSpec/DescribeClass, RSpec/LeakyLocalVariable, RSpec/BeforeAfterAll, RSpec/ExampleLength, Layout/LineLength, Metrics/MethodLength, Metrics/AbcSize

# Replays the shared unitsml UCUM corpus
# (github.com/unitsml/unitsml-testsuite, corpora/ucum) — the same oracle
# unitsml-ts replays for UCUM parity. Point UCUM_CORPUS_DIR at a checkout of
# the testsuite repository; the CI workflow does this automatically.
RSpec.describe "unitsml-testsuite UCUM corpus" do
  corpus_dir = ENV.fetch("UCUM_CORPUS_DIR", nil)
  corpus_file = corpus_dir && File.join(corpus_dir, "expected-ucum.json")

  before(:all) do
    unless corpus_file
      skip "UCUM_CORPUS_DIR not set — clone unitsml/unitsml-testsuite " \
           "and point UCUM_CORPUS_DIR at corpora/ucum to enable the " \
           "shared replay"
    end
    skip "no corpus at #{corpus_file}" unless corpus_file && File.exist?(corpus_file)
  end

  it "matches the frozen UCUM vectors for every corpus case" do
    skip "UCUM_CORPUS_DIR not set" unless corpus_file && File.exist?(corpus_file)

    corpus = JSON.parse(File.read(corpus_file))
    failures = []
    corpus.fetch("cases").each do |case_entry|
      check_case(case_entry, failures)
    rescue StandardError => e
      failures << "#{case_entry['id']}: #{e.class}: #{e.message.lines.first&.strip}"
    end

    expect(failures).to eq([])
  end

  def check_case(case_entry, failures)
    case case_entry.fetch("kind")
    when "to_ucum" then check_to_ucum(case_entry, failures)
    when "from_ucum" then check_from_ucum(case_entry, failures)
    when "ucum_error" then check_error(case_entry, failures)
    else
      failures << "#{case_entry['id']}: unknown kind #{case_entry['kind'].inspect}"
    end
  end

  def check_to_ucum(case_entry, failures)
    actual = Unitsml.to_ucum(Unitsml.parse(case_entry.fetch("expression")))
    expected = case_entry.fetch("expected")
    return if actual == expected

    failures << "#{case_entry['id']}: expected #{expected}, got #{actual}"
  end

  def check_from_ucum(case_entry, failures)
    formula = Unitsml.from_ucum(case_entry.fetch("code"))
    expected = case_entry.fetch("expected")
    unless formula.norm_text == expected
      failures << "#{case_entry['id']}: expected #{expected}, got #{formula.norm_text}"
    end
    return unless case_entry["round_trip"]

    code = Unitsml.to_ucum(formula)
    return if code == case_entry["code"]

    failures << "#{case_entry['id']}: round trip gave #{code}"
  end

  def check_error(case_entry, failures)
    run_error_operation(case_entry)
    failures << "#{case_entry['id']}: expected #{case_entry['error']}, " \
                "nothing raised"
  rescue Unitsml::Errors::UcumError => e
    return if Regexp.new(case_entry.fetch("matches")).match?(e.message)

    failures << "#{case_entry['id']}: #{e.message.inspect} does not match " \
                "#{case_entry['matches'].inspect}"
  end

  def run_error_operation(case_entry)
    if case_entry["direction"] == "to"
      Unitsml.to_ucum(Unitsml.parse(case_entry.fetch("expression")))
    else
      Unitsml.from_ucum(case_entry.fetch("code"))
    end
  end
end
# rubocop:enable RSpec/DescribeClass, RSpec/LeakyLocalVariable, RSpec/BeforeAfterAll, RSpec/ExampleLength, Layout/LineLength, Metrics/MethodLength, Metrics/AbcSize
