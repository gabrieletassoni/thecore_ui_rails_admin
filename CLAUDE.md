# CLAUDE.md — thecore_ui_rails_admin

Rails engine gem that wires [RailsAdmin](https://github.com/railsadminteam/rails_admin) into a
Thecore host application: Devise + CanCanCan glue, a base controller with shared error handling,
per-model RailsAdmin concerns for the core auth/backend-commons models, custom root/member/collection
actions, i18n locales, and a default `navigation_label`/`navigation_icon` for any model without its
own concern. Public gem on RubyGems; lives as a git submodule inside a parent Thecore application.

## Where things are

```
lib/thecore_ui_rails_admin.rb      entry point; engine.rb is a bare Rails::Engine, no hooks
config/initializers/after_initialize.rb   the wiring hub: to_prepare (controllers, model concerns, reapply after a reload), after_initialize (base config, actions)
lib/thecore_ui_rails_admin/rails_admin_config.rb   base RailsAdmin config, configure_rails_admin hook, reapply after a dev reload
config/initializers/concern_*.rb   per-model RailsAdmin concerns + concern_default_navigation.rb
config/initializers/abilities.rb   Abilities::ThecoreUiRailsAdmin (+ final_abilities.rb: rules no role lifts)
lib/root_actions/  lib/member_actions/  lib/collection_actions/   custom RailsAdmin actions
lib/rails_admin_abstract_controller.rb   RailsAdmin parent controller (rescue_from, locale)
config/locales/{en,it}.thecore_ui_ra.yml   db/migrate (SavedFilter, UserPreference)
test/dummy/                        PostgreSQL-only dummy app
docs/adr/  docs/agents/
```

## Read before working on…

| Topic | File |
| --- | --- |
| Wiring hub, per-model concerns, root/member/collection actions, controller concerns, abilities, migrations, locales, ATOM isolation | `docs/agents/architecture.md` |
| Default navigation label/icon for models with no concern (`DefaultModuleRegistry`, override order) | `docs/agents/default-navigation.md` |
| Dummy app, Postgres test DB, boot stubs, authenticated request tests | `docs/agents/test-infrastructure.md` |
| CodeQL, secret scanning, Dependabot, `config/brakeman.ignore` | `docs/agents/security-scanning.md` |
| Issues (GitHub), triage labels, glossary/ADR layout | `docs/agents/issue-tracker.md`, `triage-labels.md`, `domain.md` |

## Commands

```bash
# One-time: create the Postgres test database (from test/dummy)
(cd test/dummy && RAILS_ENV=test bin/rails db:create)

# A test DB of your own (parallel runs): THECORE_UI_RA_TEST_DB=<name> on db:create and on the test commands

# Run the whole suite (from inside the submodule directory), as CI does;
# JUNIT_REPORT_DIR=tmp/junit also writes the JUnit XML
BUNDLE_GEMFILE=Gemfile bundle exec rake test

# Run one file
BUNDLE_GEMFILE=Gemfile RAILS_ENV=test bundle exec ruby -Itest test/thecore_ui_rails_admin_test.rb

# Bundle install
BUNDLE_GEMFILE=Gemfile bundle install
```

Tests run on PostgreSQL only (never SQLite) and are safe with the devcontainer's `DATABASE_URL`
set — no need to unset it; see `docs/agents/test-infrastructure.md`.

## Rules

- **ATOM isolation**: this gem never assumes a specific model's *domain* logic — it only injects
  RailsAdmin configuration onto models defined elsewhere (host app, `thecore_auth_commons`,
  `thecore_backend_commons`). `model_driven_api` is not a dependency: nothing here may reference it.
- Field-level RailsAdmin configuration lives only in hand-written `ThecoreUiRailsAdmin<Model>Concern`s;
  the default concern only ever sets `navigation_label`/`navigation_icon`, never field-level config.
- Keep `RailsAdmin::Config::Actions.all` called (end of `apply_base_rails_admin_config`) before this gem's own action
  files are required, or the base actions (and every `edit_path`/`index_path`) silently disappear.
- Action files (`lib/{root,member,collection}_actions/*.rb`, here and in every ATOM) are `load`ed again after a
  development reload (UIRA-063): only `add_action`, any constant guarded with `unless defined?`. Other ATOMs give
  RailsAdmin configuration that is not an action through `ThecoreUiRailsAdmin.configure_rails_admin` (UIRA-064).
- Any table touched on a request path in tests — even behind a `rescue` — must exist: a failed
  statement aborts the Postgres transactional-test transaction.
- Secret scanning push protection: if it fires on a real secret, remove it from the commit and
  rotate the secret; never bypass it.
- CI and publishing: the ATOM test standard (thecore docs/GUIDE.md section 4.2.3). `.github/workflows/gempush.yml` is only a thin caller of the ATOM CI line `atom-ci/v3` (lint, Dummy app tests with the `.coverage-floor.yml` floor, gem SBOM, brakeman + bundler-audit, licence report; release and nightly), never a copy of its jobs. A version in `lib/*/version.rb` with no tag yet, pushed to `release/3`, is published to RubyGems only when every job is green, with the SBOM and the JUnit report on the GitHub release. Lint blocks since the 2026-12-10 freeze in `.rubocop_todo.yml`: new code adds no offence, old ones are fixed when touched, never by mass autocorrect. The licence gate blocks (`licence-gate: blocking`): this gem declares MIT (#20) and nested_form, which rails_admin 3.x requires, passes by the line's licence clarification (#21; rails_admin 4.0 drops it). Never bump the version unless a release is intended.
- Behaviour inventory: `docs/BEHAVIOUR_INVENTORY.md` (thecore ADR 0013); its Optional integrations table classifies every guard on a constant outside the gemspec's closure (ADR 0014). This gem carries thecore_settings' RailsAdmin config (`concern_settings.rb`, `_setting_value.html.erb`, SET-007/SET-008) since 3.10.0 and requires thecore_settings >= 3.7.0 (3.10.1: no `html`, `code` or `simple_format_raw` editor, those kinds left thecore_settings in 3.7.0).
- Keep this file, or the `docs/agents/` file it points to, accurate whenever the behaviour it
  describes changes.

## Agent skills

### Issue tracker

Tasks, issues, bugs, tickets and specs for this repository live **only** in its GitHub Issues
(`gabrieletassoni/thecore_ui_rails_admin`), handled with the `gh` CLI. See `docs/agents/issue-tracker.md`.

**Mandatory rule.** Whenever a skill or development work creates, reads, updates, comments on,
assigns, blocks or closes a task, issue, bug, ticket or spec (for example /to-tickets, /to-spec,
/triage, /wayfinder, /implement, /diagnosing-bugs, /code-review, closing a piece of work, a bug found
during a session), do it in this repository's GitHub Issues following `docs/agents/issue-tracker.md`.
Never use private tracker, `.scratch/` or local Markdown files as a tracker: private tracker is only for the repositories
on Bancolini's GitLab. `#123` means a GitHub issue number of this repository. If `gh` doesn't work,
stop and say so instead of falling back to another tracker.

### Triage labels

The five canonical triage roles map to GitHub labels with the same name (`needs-triage`,
`needs-info`, `ready-for-agent`, `ready-for-human`, `wontfix`). See `docs/agents/triage-labels.md`.

### Domain docs

Single-context: one `GLOSSARY.md` and `docs/adr/` at the repo root, created lazily when the first
term or decision is resolved. See `docs/agents/domain.md`.

### Skills

Matt Pocock's skills come from the `mattpocock-skills` Claude Code plugin installed on the
developer's **host** (`claude plugins install mattpocock-skills`, official marketplace), never
vendored here: no `.agents/skills/`, `.claude/commands/` or `skills-lock.json`. Its `ask-matt` skill
maps how the skills connect.
