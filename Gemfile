# frozen_string_literal: true

source "https://rubygems.org"

# Specify your gem's dependencies in unitsml.gemspec
gemspec

gem "canon"
gem "nokogiri"
gem "plurimath"
gem "pry"
gem "rake"
gem "rspec"
gem "rubocop"
gem "rubocop-performance"
gem "rubocop-rake"
gem "rubocop-rspec"
gem "simplecov"

# Wave pins for the unitsdb v2.2.4 data (status boundary): drop once the
# unitsdb gem 2.2.17 and asciiunits gem 0.1.11 are released.
gem "unitsdb", github: "unitsml/unitsdb-ruby", branch: "release/2.2.17-data-v2.2.3",
  submodules: true
gem "asciiunits", github: "unitsml/asciiunits", branch: "chore/unitsdb-v2.2.4"
