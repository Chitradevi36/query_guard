# QueryGuard

**Set query budgets per Rails controller action. Get warnings when requests exceed them.**

[![Gem Version](https://badge.fury.io/rb/query_guard.svg)](https://rubygems.org/gems/query_guard)
[![Downloads](https://img.shields.io/gem/dt/query_guard)](https://rubygems.org/gems/query_guard)
[![CI](https://github.com/Chitradevi36/query_guard/actions/workflows/queryguard.yml/badge.svg)](https://github.com/Chitradevi36/query_guard/actions)
[![codecov](https://codecov.io/gh/Chitradevi36/query_guard/branch/main/graph/badge.svg)](https://codecov.io/gh/Chitradevi36/query_guard)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE.txt)

QueryGuard is a performance linter for your database layer. You declare how many
queries (and how much DB time) an action is allowed to use. When a request goes
over, QueryGuard logs it, notifies you, or raises, depending on the mode you pick.

![QueryGuard demo: posts#index exceeds its query budget](examples/demo/demo.gif)

```
[QueryGuard::Budget] posts#index: Query count exceeded (11 > 5)
```

Read the background: [Why Bullet Isn't Enough: Per-Request Query Budgets for Rails](https://dev.to/chitradevi36/why-bullet-isnt-enough-per-request-query-budgets-for-rails-33eh)

## Why QueryGuard?

Bullet and Prosopite find N+1 patterns. QueryGuard answers a different question:
*"Is this endpoint doing more database work than we agreed it should?"* Fifty
perfectly eager-loaded queries are not an N+1, but they can still be too many.

| | QueryGuard | Bullet | Prosopite |
|---|:---:|:---:|:---:|
| Per-action query count budget | yes | no | no |
| Per-action DB time budget | yes | no | no |
| Background job budgets | yes | no | no |
| log / notify / raise enforcement | yes | partial | partial |
| RSpec budget matcher | yes | no | no |
| N+1 detection | no | yes | yes |

They work well together. Use an N+1 detector to find patterns and QueryGuard to
keep the totals from creeping back up.

## Installation

QueryGuard 1.0 is currently in beta, so ask for it explicitly. A plain
`gem "query_guard"` still installs the older 0.5.2 release.

```ruby
# Gemfile
gem "query_guard", "~> 1.0.0.beta1", group: %i[development test]
```

```bash
bundle install
```

*Requires Ruby 3.1+. Tested on Rails 7.1 and 8.1.*

## Quick start

```ruby
# config/initializers/query_guard.rb
QueryGuard.configure do |config|
  config.budget.mode = :log                      # :log, :notify or :raise
  config.budget.for("posts#index", count: 10, duration_ms: 200)
  config.budget.for("posts#show",  count: 5)
  config.budget.for_job("EmailJob", count: 50)
end
```

## Enforcement modes

| Mode | Behaviour | Good for |
|---|---|---|
| `:log` | Writes a warning to the Rails log | production, first rollout |
| `:notify` | Calls your `on_violation` callback | Sentry, Datadog, Slack |
| `:raise` | Raises `QueryGuard::Budget::Violation` | tests and CI |

```ruby
config.budget.mode = :notify
config.budget.on_violation = ->(violation) { Sentry.capture_message(violation.inspect) }
```

## Tracing in the console or in code

```ruby
result, report = QueryGuard.trace("dashboard") { DashboardBuilder.call(user) }
report.query_count
report.total_duration_ms
```

## RSpec

```ruby
require "query_guard/rspec"

it "stays within budget" do
  expect { get "/posts" }.to_not exceed_query_budget(count: 10)
end

# or reuse a named budget
it "respects the posts#index budget" do
  expect { get "/posts" }.to_not exceed_query_budget("posts#index")
end
```

## Configuration reference

| Option | Default | Description |
|---|---|---|
| `enabled_environments` | `[:development, :test]` | Environments where QueryGuard is active |
| `max_queries_per_request` | `100` | Global fallback query limit |
| `max_duration_ms_per_query` | `100.0` | Queries slower than this are flagged as slow |
| `budget.mode` | `:log` | Enforcement mode |
| `budget.for(key, count:, duration_ms:)` | none | Budget for a `controller#action` |
| `budget.for_job(job, count:, duration_ms:)` | none | Budget for a background job (only checked via `QueryGuard.trace` for now) |
| `stats_path` | `tmp/query_guard/stats.json` | Where per-action stats are written (`nil` disables) |

## Stats file for editor tooling

After each request with a known `controller#action`, QueryGuard writes the latest
counts to `tmp/query_guard/stats.json`. Change the location with
`config.stats_path = "..."`, or set it to `nil` to turn this off.

```json
{
  "schema_version": 1,
  "actions": {
    "posts#index": { "query_count": 11, "total_duration_ms": 0.29, "budget": { "count": 5 },
                     "violations": ["budget_exceeded_count"], "updated_at": "..." }
  }
}
```

## CI

Run your test suite with budgets in `:raise` mode and the build fails when a
budget is exceeded:

```ruby
# config/environments/test.rb or spec/rails_helper.rb
QueryGuard.config.budget.mode = :raise
```

## Try it

A runnable demo with a deliberate N+1 lives in [examples/demo](examples/demo):

```bash
gem install activerecord sqlite3
ruby -Ilib examples/demo/demo.rb
```
## Not included

The migration risk analyzer, the `queryguard` CLI, the SaaS uploader and the
security checks are no longer part of the gem. Their code is kept in
[extracted/](extracted) until it moves to separate gems. For migration safety use
[Strong Migrations](https://github.com/ankane/strong_migrations). See the
[CHANGELOG](CHANGELOG.md).

## Contributing

```bash
git clone https://github.com/Chitradevi36/query_guard.git
cd query_guard
bundle install
bundle exec rspec
```

Bug reports and pull requests are welcome at
[github.com/Chitradevi36/query_guard](https://github.com/Chitradevi36/query_guard/issues).

## License

MIT. See [LICENSE.txt](LICENSE.txt).
