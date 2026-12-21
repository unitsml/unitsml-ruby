# frozen_string_literal: true

# Emits this runtime's per-case parity record over the SHARED
# unitsml-testsuite render corpus (github.com/unitsml/unitsml-testsuite,
# corpora/renders) for the differential parity workflow: the Ruby and
# TypeScript runtimes replay the same pinned corpus and the parity job
# asserts their records are identical.
#
#   CORPUS_DIR=... ruby scripts/parity_replay.rb out/parity.json
#
# The XML normalizer here must stay character-for-character identical to
# scripts/parity-replay.ts in unitsml-ts: both sides are compared after
# this reduction.
require "json"

require "unitsml"

CORPUS_GENERATIONS = %w[v6 v5 v4 v3 v2 v1].freeze

NAMED_ENTITIES = {
  "micro" => "µ", "Omega" => "Ω", "deg" => "°", "prime" => "′",
  "minus" => "−", "sdot" => "⋅", "amp" => "&", "lt" => "<", "gt" => ">",
  "quot" => '"', "apos" => "'", "nbsp" => " "
}.freeze

def corpus_file(corpus_dir)
  CORPUS_GENERATIONS.each do |generation|
    name = if generation == "v1"
             "expected-renders.json"
           else
             "#{generation}/expected-renders.json"
           end
    path = File.join(corpus_dir, name)
    return path if File.exist?(path)
  end
  nil
end

def decode_entities(xml)
  xml.gsub(/&#x([0-9a-fA-F]+);/) { [Regexp.last_match(1).to_i(16)].pack("U") }
    .gsub(/&#(\d+);/) { [Regexp.last_match(1).to_i].pack("U") }
    .gsub(/&([a-zA-Z]+);/) do
    NAMED_ENTITIES.fetch(Regexp.last_match(1),
                         Regexp.last_match(0))
  end
end

# The xml prefix is predefined by XML, so declaring it is a serializer
# choice: one runtime emits xmlns:xml on an element, the other does not.
def normalize_xml(xml)
  reduced = xml.gsub(/>\s+</, "><").gsub(/\s+/, " ").tr('"', "'")
    .gsub(/ xmlns:xml='[^']*'/, "")
  decode_entities(reduced).strip
end

def render_record(entry)
  input = entry.fetch("input")
  renders = entry.fetch("renders")
  formula = Unitsml::Parser.new(input).parse
  record = {
    "norm_text" => formula.norm_text,
    "asciimath" => formula.to_asciimath,
    "xml" => normalize_xml(formula.to_xml),
  }
  record["mathml"] = normalize_xml(formula.to_mathml) if renders.key?("mathml")
  record["latex"] = formula.to_latex if renders.key?("latex")
  record["html"] = normalize_xml(formula.to_html) if renders.key?("html")
  record["unicode"] = formula.to_unicode if renders.key?("unicode")
  record.merge("status" => "ok")
rescue StandardError => e
  { "status" => "threw", "error" => e.message.lines.first.to_s.strip }
end

def case_record(entry)
  head = { "input" => entry.fetch("input"), "kind" => entry.fetch("kind") }
  return head.merge("status" => "skipped") if entry["kind"] == "ruby_error"

  head.merge(render_record(entry))
end

out_path = ARGV[0]
abort "usage: ruby scripts/parity_replay.rb <out.json>" unless out_path

corpus_dir = ENV.fetch("CORPUS_DIR") do
  File.expand_path("../unitsml-testsuite/corpora/renders", __dir__)
end
path = corpus_file(corpus_dir)
abort "no corpus under #{corpus_dir}" unless path

cases = JSON.parse(File.read(path)).fetch("cases").map do |entry|
  case_record(entry)
end
File.write(out_path, "#{JSON.pretty_generate(
  { 'corpus' => path, 'runtime' => 'unitsml-ruby', 'cases' => cases },
)}\n")
warn "parity record: #{cases.size} cases -> #{out_path}"
