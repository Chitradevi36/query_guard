# Phase 2 distribution kit

Nothing here has been posted. Every item needs you to review it and publish it
from your own accounts. Adjust the wording so it sounds like you.

## Order of operations

| Week | Action | Prerequisite |
|---|---|---|
| 1 | Publish `1.0.0.beta1` to RubyGems, record the demo GIF, add `CODECOV_TOKEN` to the repo secrets | `bundle exec rake build`, `gem push` (your call) |
| 2 | Blog post 1 on dev.to, then r/ruby and r/rails | GIF in README |
| 3 | Submit post 1 to Ruby Weekly | post 1 live |
| 4 | Blog post 2 (only with real numbers), then Show HN | metrics measured |
| 6 | Blog post 3 | none |
| After feedback | Tag `1.0.0` | beta feedback addressed |

## Ruby Weekly submission

Submit at https://rubyweekly.com/ (the "submit a link" form).

> **Why Bullet Isn't Enough: Per-Request Query Budgets for Rails**
> A look at a gap in Rails performance tooling: endpoints that run 50 individually
> reasonable queries, which N+1 detectors don't flag. Introduces per-action query
> budgets with log, notify and raise modes, plus an RSpec matcher, via the
> QueryGuard gem.
> https://dev.to/chitradevi36/why-bullet-isnt-enough-per-request-query-budgets-for-rails-33eh

## r/ruby and r/rails

Check each subreddit's self-promotion rules first and tag it as a project post.

> **Title:** Query budgets per Rails controller action (feedback wanted)
>
> I've been working on a small gem that lets you set a max query count and DB time
> per `controller#action`, and warns, notifies or raises when a request goes over.
> It's meant to sit next to Bullet/Prosopite, not replace them: they find N+1
> patterns, this enforces a total.
>
> ```ruby
> config.budget.for("posts#index", count: 10, duration_ms: 200)
> ```
>
> It also has an RSpec matcher (`exceed_query_budget`). Repo: https://dev.to/chitradevi36/why-bullet-isnt-enough-per-request-query-budgets-for-rails-33eh.
> I'd like to know whether the per-action budget idea fits how your team works, and
> what's missing before you'd try it.

## Show HN

> **Show HN: Query budgets for Rails controllers**
>
> QueryGuard lets you set a maximum query count per Rails controller action and
> raise (in CI) or log (in production) when a request exceeds it. N+1 detectors
> find wasteful patterns; this catches the endpoint that grew to 50 reasonable
> queries. Open source, MIT. https://dev.to/chitradevi36/why-bullet-isnt-enough-per-request-query-budgets-for-rails-33eh

Post it when you can watch the thread for a few hours and answer comments.

## X / Twitter thread

1. Your Rails endpoint has no N+1 and still runs 48 queries. Bullet is quiet. How
   do you notice? A query budget.
2. A budget is a max query count per controller action, like a bundle-size budget
   for the front end.
3. `config.budget.for("posts#index", count: 10)`. Log in production, raise in CI.
4. Screenshot of the demo output (`posts#index: Query count exceeded (11 > 5)`).
5. It also ships an RSpec matcher. Repo: https://dev.to/chitradevi36/why-bullet-isnt-enough-per-request-query-budgets-for-rails-33eh

## Ruby Discord / Slack

Share in a channel that allows project posts. One short message plus the repo
link, and don't cross-post the same text to several channels at once.

## SEO keywords per post

| Post | Primary keyword |
|---|---|
| 1 | bullet gem alternative, rails too many queries |
| 2 | rails slow query detection, rails database performance |
| 3 | rails query budget, rails query count per action |

Use the primary keyword in the title or first paragraph, and link the three posts
to each other.

## Metrics to watch

Track weekly: RubyGems downloads, GitHub stars and issues, and which post sends
the most traffic. If a channel produces nothing after two posts, drop it.
