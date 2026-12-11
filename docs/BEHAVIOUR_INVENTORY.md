# Behaviour inventory: thecore_ui_rails_admin

- **ATOM**: thecore_ui_rails_admin, release line 3 (3.10.0)
- **Last full audit**: none
- **Seams**: [Settings RailsAdmin config](#settings-railsadmin-config) · Wiring hub (`after_initialize.rb`: parent controller, auth, excluded models) (not drafted) · Per-model RailsAdmin concerns and default navigation (not drafted) · Root actions (`general_computation`, `active_job_monitor`, `push_notification_test`) (not drafted) · Member actions (`change_password`, `test_ldap_server`) (not drafted) · Collection actions (`save_filters`, `load_filters`) (not drafted) · Abilities (not drafted) · Export and bulk delete concerns (not drafted) · UserPreference and SavedFilter models (not drafted) · Layouts and assets (not drafted)

The functional description of this ATOM and its test backlog (thecore ADR 0013). Entries are
drafted and confirmed seam by seam with the `behaviour-inventory` skill (thecore-skills plugin);
only `confirmed` entries drive `/tdd`, and test names start with the entry id (prefix `UIRA-`, to
confirm with the first draft; the entries moved from thecore_settings keep their `SET-` ids).
Inventory, tests and code change in the same commit.

## Settings RailsAdmin config

thecore_settings' `ThecoreSettings::Setting` in RailsAdmin: `ThecoreUiRailsAdminSettingsConcern`
(`config/initializers/concern_settings.rb`) and the `rails_admin/main/_setting_value.html.erb`
partial. Moved here from thecore_settings 3.5.0 with its two entries, confirmed there on
2026-11-30 (thecore ADR 0014 kind A, #23). Which keys are secret, and that a blank save keeps a
secret, stay thecore_settings' behaviour (SET-001 to SET-006, SET-010).

| id | risk | status | test |
| --- | --- | --- | --- |
| SET-007 | security | confirmed | `test/settings_rails_admin_test.rb` |
| SET-008 | security | confirmed | `test/settings_rails_admin_test.rb` |

**SET-007 RailsAdmin shows only whether it is set.** Given a secret, when it appears in the list,
show or export, then the value cell is `••••••••` if stored and non-blank, `-` otherwise. (The show
page is not reachable for settings: `Abilities::ThecoreUiRailsAdmin` forbids `:show`.)

**SET-008 RailsAdmin edit form never prefills it.** Given a stored secret, when its edit form
renders, then the field is an empty password input (`autocomplete="new-password"`) with the
placeholder "Set: leave empty to keep it". It has no placeholder when nothing is stored.

## Optional integrations

Every guard on a constant outside the gemspec's dependency closure, classified at the ATOM test
standard adoption (#23, 2026-12-10) per thecore ADR 0014. "No host loads it" was checked against
the release/3 host lockfiles (MyTask IMAS, mydeli-default/-luxottica, myiot-default,
myprint-default, mytask-default, mytrack-default, mywarehouse-bancolini/-default/-depetro/-imas).

| guard | seam | kind | action |
| --- | --- | --- | --- |
| thecore_settings' `Object.const_defined?('RailsAdmin')` and `base.respond_to?(:rails_admin)` (its `RailsAdminConfig`) | Settings RailsAdmin config | A | moved here from thecore_settings 3.5.0, with SET-007 and SET-008 and their tests; released as a pair: the gemspec requires thecore_settings >= 3.5.0, >= 3.7.0 since 3.10.1 (the edit partial lost the `html`, `code` and `simple_format_raw` editors with those kinds, thecore_settings#41) |
| `config/initializers/after_initialize.rb` `UsedToken rescue puts ...` (model_driven_api, not a dependency) | Wiring hub | D | the constant probe is deleted: `"UsedToken"` is excluded from RailsAdmin by name, which RailsAdmin accepts and which is harmless when model_driven_api is absent (`test/used_token_hidden_test.rb`) |
| `ApplicationController`, `User`, `Ability`, `ApplicationCable::Connection` (unguarded, used in `after_initialize.rb` and the engines it builds on) | Wiring hub | C | host contract: the host's classes; the Dummy app's `test/dummy/app/models` and `app/channels` stand in for them |

Not integrations: `defined?(ThecoreBackgroundJobs)` in `ThecoreUiRailsAdmin.jobs_monitor_path`
(thecore_background_jobs is in the closure, via thecore_backend_commons; the `respond_to?(:monitor_path)`
fallback covers thecore_background_jobs < 3.1). `ThecoreSettings::Setting ... rescue "Thecore"` in
`main_app_name` (thecore_settings is in the closure; the rescue covers a missing table). The
`asset_source` branches of `layouts/rails_admin/_controller_assets.html.erb` mirror RailsAdmin's own
layout for the asset sources RailsAdmin supports (every release/3 host uses `:sprockets`).
`safe_constantize` / `constantize` in `rails_admin_filter_controller_helper.rb` and
`general_computation` resolve a model name given at runtime, not an optional gem.
