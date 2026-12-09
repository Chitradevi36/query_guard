<!--
DO NOT PUBLISH AS-IS.
The plan's title ("How We Cut API Response Time 40%") assumes a result that has
not been measured yet. Every [MEASURE] below must be filled with real numbers
from orderlane_pro. If the real improvement is not 40%, change the title to the
real figure. Do not publish invented metrics.
-->

---
title: "How We Cut [MEASURE: endpoint] Response Time by [MEASURE: %] With Query Budgets"
tags: ruby, rails, performance, casestudy
---

## The app

[orderlane_pro: one paragraph. What it does, Rails version, database, rough
traffic.]

## Step 1: find the baseline

Add QueryGuard in `:log` mode with no budgets and note the query counts:

```ruby
QueryGuard.configure do |config|
  config.budget.mode = :log
end
```

Use `QueryGuard.trace` or the stats file (`tmp/query_guard/stats.json`) to list
the heaviest actions.

| Action | Queries | DB time | p95 response |
|---|---|---|---|
| [MEASURE] | [MEASURE] | [MEASURE] | [MEASURE] |

## Step 2: set budgets just above today's numbers

```ruby
config.budget.for("[action]", count: [current + small margin])
```

## Step 3: fix the worst offenders

For each violation, what was the cause and what was the fix?

| Action | Cause | Fix | Queries before / after |
|---|---|---|---|
| [MEASURE] | [e.g. missing `includes`] | [change] | [MEASURE] |

Show one real before/after code diff here.

## Step 4: lock it in

Switch to `:raise` in the test environment and add `exceed_query_budget`
request specs for the fixed actions.

## Results

| Metric | Before | After |
|---|---|---|
| Queries per request ([action]) | [MEASURE] | [MEASURE] |
| p95 response time | [MEASURE] | [MEASURE] |

State how you measured it (tool, period, traffic) so readers can trust the numbers.

## What didn't work

[One honest paragraph. Posts with no caveats read as marketing.]
