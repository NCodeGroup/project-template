### Changed

- `template/.github/workflows/code-review.yml` pins NCodeGroup/code-review v1.12.0 and passes the review step `anthropic-api-key`, `copilot-token` and `variables: ${{ toJSON(vars) }}` and the outcomes step `variables`, so a repository or organization variable named `NCODE_REVIEW_<NAME>` sets a review setting such as the provider. A project's own `code-review.yml` takes these lines by hand, and a project checks its repository and organization variables for an `NCODE_REVIEW_` name it doesn't intend to apply.
