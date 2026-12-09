---
title: "Why Bullet Isn't Enough: Per-Request Query Budgets for Rails"
tags: ruby, rails, performance, activerecord
published: https://dev.to/chitradevi36/why-bullet-isnt-enough-per-request-query-budgets-for-rails-33eh
---

![QueryGuard demo: posts#index exceeds its query budget](https://raw.githubusercontent.com/Chitradevi36/query_guard/main/examples/demo/demo.gif)

Bullet is one of the best things that ever happened to Rails performance. It
tells you when you have an N+1 and when you eager-load something you never use.
If you don't run it in development, start today.

But there is a class of slow endpoint that Bullet will never flag, because
nothing about it is *wrong*.

## The endpoint with 48 perfectly good queries

Picture a dashboard action (a hypothetical one). Someone added a recent-activity panel last year. Then
a billing summary. Then a notifications badge. Each one loads its data with a
clean, eager-loaded query. No N+1 anywhere. Bullet is quiet.

The action now runs 48 queries. Nobody decided that. It crept up one reasonable
pull request at a time, and the first time anyone notices is when the p95 graph
bends.

Bullet answers *"is this query pattern wasteful?"* The question here is a
different one: *"is this endpoint doing more database work than we agreed it
should?"*

## Query budgets

A query budget is a limit you set per endpoint, the same way a performance
budget works for front-end bundle size:

```ruby
# config/initializers/query_guard.rb
QueryGuard.configure do |config|
  config.budget.mode = :log
  config.budget.for("dashboards#show", count: 15, duration_ms: 250)
  config.budget.for("posts#index",     count: 10)
end
```

When a request goes over, you hear about it:

```
[QueryGuard::Budget] posts#index: Query count exceeded (11 > 5)
```

That line comes from the demo in the repo, a ten-post index with a deliberate
N+1 against a budget of 5. The same kind of budget would also catch the 48-query
dashboard, which is the case an N+1 detector can't see.

## Three ways to enforce it

| Mode | What happens | Where to use it |
|---|---|---|
| `:log` | Warning in the Rails log | production, first rollout |
| `:notify` | Calls your callback | Sentry, Datadog, Slack |
| `:raise` | Raises `QueryGuard::Budget::Violation` | tests and CI |

A sensible rollout: set budgets slightly above what each action uses today, run
in `:log` for a week, then switch to `:raise` in your test environment so a pull
request that adds ten queries fails before it merges.

## Catching regressions in specs

```ruby
require "query_guard/rspec"

RSpec.describe "Dashboard", type: :request do
  it "stays within its query budget" do
    expect { get "/dashboard" }.to_not exceed_query_budget(count: 15)
  end
end
```

## Use it alongside Bullet

This is not a replacement. Keep Bullet for N+1 patterns and use QueryGuard for
the totals. Bullet fixes the shape of your queries. A budget keeps the number from
creeping back up afterwards.

## Try it

QueryGuard 1.0 is in beta, so ask for it explicitly:

```ruby
gem "query_guard", "~> 1.0.0.beta1", group: %i[development test]
```

- Repo: https://github.com/Chitradevi36/query_guard
- To run the demo, clone the repo and run `ruby -Ilib examples/demo/demo.rb` (it needs the `activerecord` and `sqlite3` gems).

I'd like to hear which budget numbers feel right for your app, and what the first
violation you catch turns out to be.
