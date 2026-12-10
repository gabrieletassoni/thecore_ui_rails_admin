# Security scanning

> Moved verbatim from `CLAUDE.md` on 2026-11-11 (CodeQL, secret scanning, Dependabot, brakeman.ignore). `CLAUDE.md` points here; keep this file accurate whenever the behaviour it describes changes.

Configured in the GitHub repository settings, not in files:

- **CodeQL** default setup (Ruby, the Actions workflows, and JavaScript/TypeScript where the gem
  ships any): on every push to `release/3`, on pull requests and weekly. Findings: Security → Code
  scanning.
- **Secret scanning with push protection**: a push containing a recognised secret is rejected. If it
  fires on a real secret, remove it from the commit and rotate the secret; never bypass it.
- **Dependabot alerts and security updates**, but no `dependabot.yml`, so no routine version-bump
  pull requests. This gem commits no `Gemfile.lock`, so Dependabot only sees the gemspec and the
  workflow Actions.
- CodeQL and Dependabot findings never block a release: GitHub notifies the owner. When one needs
  work, open a GitHub issue (see Agent skills in `CLAUDE.md`).

In files, run by the ATOM CI line (`.github/workflows/gempush.yml`, thecore ADR 0011, #23):

- **brakeman** (blocking) and **bundler-audit** on a freshly resolved `Gemfile.lock` (reports at push,
  blocks at release and nightly). An accepted bundler-audit finding goes in `.bundler-audit.yml`, one
  `- <id> # expires YYYY-MM-DD: <note>` per line (none today).
- **Licence gate** on the gem SBOM (thecore ADR 0015), report-only until the gate is switched to
  blocking in the caller (see `CLAUDE.md`, Publishing).
- `config/brakeman.ignore` records the High `ForgerySetting` on
  `RailsAdminAbstractController` as a false positive: `RailsAdmin::ApplicationController`, which
  inherits from it, calls `protect_from_forgery(RailsAdmin::Config.forgery_protection_settings)`
  itself (default `with: :exception`). Each entry's `note` says why.
