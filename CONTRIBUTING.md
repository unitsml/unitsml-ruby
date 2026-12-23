# Contributing

Contributions to `unitsml-ruby` are welcome.

## Development

```bash
bundle install
bundle exec rake          # specs
bundle exec rspec         # specs only
bundle exec rubocop       # lint
```

The render and conversion corpora replay the pinned
`unitsml/unitsml-testsuite` commit (`spec/fixtures/testsuite-pin.yml`). Point
`CORPUS_DIR` and `CONVERSION_CORPUS_DIR` at a checkout of the testsuite to
enable the corpus specs locally; CI does this automatically.

## Pull Requests

- Branch from `main`; never commit or push directly to `main`.
- Keep changes focused and add or update specs for behavior changes.
- Run `bundle exec rspec` and make sure it passes.
- Do not change gem dependency requirements without maintainer agreement.

By contributing, you agree to follow the project's
[Code of Conduct](CODE_OF_CONDUCT.md).
