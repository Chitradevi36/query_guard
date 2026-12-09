---
title: "The Rails Query Budget Pattern"
tags: ruby, rails, performance, patterns
---

A **query budget** is a maximum number of database queries (and optionally total
database time) that a unit of work is allowed to use. You set it per controller
action or background job, and you enforce it automatically.

It is the same idea as a front-end performance budget: don't wait until things
are slow, decide what "too much" means and let a machine tell you when you
cross it.

## Why per action

Averages hide the problem. A site-wide "queries per request" number blends a
10-query action with a 90-query one. A budget per action gives each endpoint a
number that someone can reason about and a clear owner when it breaks.

It also encodes intent. `posts#show` should be cheap. `reports#export` is allowed
to be expensive. A budget lets those two live in the same codebase without a
single threshold that is wrong for one of them.

## How to pick the numbers

1. **Measure first.** Run in log-only mode and record the count per action.
2. **Set the budget at current usage plus a small margin.** The goal is to stop
   regressions, not to demand a rewrite.
3. **Ratchet down** when you improve an action. Lower its budget to the new level
   so the gain can't be silently lost.
4. **Treat a raise as a conversation.** If a pull request needs more queries, it
   raises the budget in the same diff, and a reviewer sees that.

## Where to enforce

| Where | Mode | Why |
|---|---|---|
| Production | log or notify | never break a request over a budget |
| CI / tests | raise | a regression fails the build before it merges |
| Local development | log | immediate feedback while coding |

## What a budget is not

- **Not an N+1 detector.** Tools like Bullet and Prosopite find a specific
  wasteful pattern. A budget can't tell you *why* a count is high, only that it
  is. They complement each other.
- **Not an APM.** It doesn't measure latency across your stack. It enforces one
  number that you control from your own code.
- **Not a substitute for caching or indexing.** It tells you where to look.

## Implementing it in Rails

The [QueryGuard](https://github.com/Chitradevi36/query_guard) gem is an
implementation of this pattern:

```ruby
QueryGuard.configure do |config|
  config.budget.mode = :log
  config.budget.for("posts#index", count: 10, duration_ms: 200)
  config.budget.for_job("EmailJob", count: 50)
end
```

```ruby
# in a spec
expect { get "/posts" }.to_not exceed_query_budget("posts#index")
```

Job budgets are declared the same way, but today they are checked when you wrap the job in `QueryGuard.trace`, not automatically.

You could build a minimal version yourself by subscribing to
`sql.active_record` and counting queries per request. What a library adds is the
per-action budget DSL, the three enforcement modes, an RSpec matcher and an
exported stats file for tooling.

## Summary

Decide what "too many queries" means for each endpoint, write it down in code,
and let CI enforce it. Slow endpoints are rarely one big mistake. They are
dozens of small reasonable changes, and a budget catches the first one that
crosses the line.
