# Changelog

All notable changes to QueryGuard will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [1.0.0.beta1] - 2026-12-09

### Added
- Rails 8 support: the `activesupport`/`rails` dependency cap is now `< 9.0`. Verified on Rails 7.1 and 8.1 (full spec suite and demo), with a Rails 8 job in CI.
- GitHub Actions CI (Ruby 3.1-3.3) with SimpleCov coverage uploaded to Codecov.
- `examples/demo`: a runnable demo with a deliberate N+1 that trips a budget.
- The Rack middleware now enforces per-action budgets (`config.budget.for("posts#index", ...)`) on real requests using the configured mode (`:log`, `:notify`, `:raise`). Previously budgets were only checked by `QueryGuard.trace` and the RSpec matcher.
- `config.stats_path` and `QueryGuard::StatsWriter`: per-action stats are written to `tmp/query_guard/stats.json` for editor tooling.

### Removed
- `block_select_star` and the `SelectStarAnalyzer` (SELECT * blocking). The advisory SELECT * risk detector remains.
- Migration analyzer, `queryguard` CLI (`exe/`) and uploader moved out of `lib/` into `extracted/` (not packaged in the gem), along with their specs and ad-hoc test scripts. Security checks (SQL-injection, exfiltration, rate and mass-assignment detection), the rate-counter store, the SaaS client/exporter and their config options were removed from the core as well. Planned to become separate gems.

### Fixed
- Explain: specific errors (`UnsupportedQueryError`, `TimeoutError`) are no longer wrapped in `AdapterError`; `server_version` works with result objects that expose `rows`; bitmap heap/index scans are no longer reported twice.
- Risk detectors: only leading-wildcard `LIKE` is flagged, common functions in `JOIN` conditions are flagged, 5+ tables counts as a complex join, `UNION ALL` is no longer flagged, and `RiskDetector.new` takes an optional name.
- Slow query findings include `metadata[:sql]`.
- `QueryGuard.configure` no longer crashes (it built a SaaS client from config options that did not exist).
- The middleware now initialises `fingerprints`/`queries` in per-request stats; the subscriber previously raised on them.
- `Config` now defines `log_prefix` and `max_query_events_per_req`, which the middleware and subscriber already used.
- `titleize` in the query risk analyzer now loads its ActiveSupport dependency.
- Added `QueryGuard::Subscriber.uninstall!`; added the `have_length` spec matcher used by existing specs.

### Changed
- Minimum Ruby version is now 3.1 (the oldest version covered by CI).
- Refocused README and gemspec description on per-request query budgets.
- Fixed placeholder repository URLs and removed v1.0/v2.0 labels from the README.

## [0.5.0] - Earlier releases

Budget system, Trace API and RSpec matcher (originally drafted as "2.0" features).

### Added

#### Budget System (Query SLOs)
- **Budget DSL**: Define query budgets per controller action via `config.budget.for("controller#action", count:, duration_ms:)`
- **Job Budgets**: Define budgets for background jobs via `config.budget.for_job(JobClass, count:, duration_ms:)`
- **Three Enforcement Modes**:
  - `:log` - Log warnings only (safe for production)
  - `:notify` - Call custom callback for monitoring integration
  - `:raise` - Raise exception (ideal for CI/testing)
- **Violation Callbacks**: `config.budget.on_violation` for integration with Datadog, Sentry, Honeybadger, etc.
- **Per-Environment Configuration**: Different budgets and modes per environment

#### Trace API
- **Manual Query Tracking**: `QueryGuard.trace(label, context:) { ... }` for console and code
- **Rich Reports**: Returns `[result, report]` with query count, duration, violations, fingerprints
- **Context Support**: Pass context hash for better debugging and correlation
- **Budget Integration**: Automatic budget violation checking in traces
- **Thread-Safe**: Properly manages thread-local stats

#### RSpec Integration
- **Budget Matcher**: `expect { ... }.to_not exceed_query_budget(count:, duration_ms:)`
- **Named Budget Matcher**: `expect { ... }.to_not exceed_query_budget("users#index")`
- **Helper Method**: `within_query_budget(count:, duration_ms:) { ... }` raises on violation
- **Auto-Configuration**: Automatically includes helpers when RSpec is loaded

#### Enhanced Fingerprinting
- **Advanced SQL Normalization**:
  - Removes string and numeric literals
  - Normalizes `IN (...)` lists
  - Collapses whitespace
  - Case-insensitive
- **Per-Fingerprint Statistics**:
  - Execution count
  - Total, min, max duration
  - First and last seen timestamps
- **Query Ranking APIs**:
  - `QueryGuard::Fingerprint.top_by_count(limit)` - Most frequent queries
  - `QueryGuard::Fingerprint.top_by_duration(limit)` - Highest total time
  - `QueryGuard::Fingerprint.top_by_avg_duration(limit)` - Slowest on average
- **Stats API**: `QueryGuard::Fingerprint.stats_for(fingerprint)` for detailed metrics
- **Process-Level Storage**: In-memory statistics per process

### Documentation
- **Comprehensive README**: Complete feature overview with comparisons to Datadog, Skylight, and Grafana
- **EXAMPLES.md**: Practical usage examples for all scenarios (development, testing, production)
- **MIGRATION.md**: Detailed v1 â†’ v2 migration guide with backward compatibility notes
- **Inline Documentation**: Well-commented code throughout all modules

### Testing
- **77 Comprehensive Tests**: 100% passing test suite
  - 19 tests for Budget module
  - 21 tests for Fingerprint module
  - 19 tests for Trace module
  - 15 tests for RSpec matchers
  - 3 tests for core integration

### Backward Compatibility
- **100% Backward Compatible**: All v1 configuration options still work
- **No Breaking Changes**: Existing code continues to function
- **Gradual Adoption**: New features can be adopted incrementally

### Changed
- Enhanced `QueryGuard::Security.fingerprint` with new `QueryGuard::Fingerprint` module
- Updated `Config` class to include `budget` accessor
- Main `QueryGuard` module now delegates to `Trace.trace` for convenience

## [0.1.0] - 2025-11-02

### Added
- Initial release
- Basic query counting per request
- Slow query detection
- SELECT * statement blocking
- SQL injection detection
- Unusual query pattern detection
- Data exfiltration monitoring
- Mass assignment detection
- HTTP export to external API
- Security threat detection
- Thread-local statistics tracking
- Middleware integration
- Rails Railtie for auto-installation
- ActiveSupport::Notifications integration
- Basic configuration DSL
