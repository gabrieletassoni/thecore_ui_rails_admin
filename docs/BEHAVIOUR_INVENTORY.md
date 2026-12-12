# Behaviour inventory: thecore_ui_rails_admin

- **ATOM**: thecore_ui_rails_admin, release line 3 (3.10.0)
- **Last full audit**: none
- **Seams**: [Settings RailsAdmin config](#settings-railsadmin-config) · Wiring hub (`after_initialize.rb`: parent controller, auth, excluded models) (not drafted) · Per-model RailsAdmin concerns and default navigation (not drafted) · Root actions (`general_computation`, `active_job_monitor`, `push_notification_test`) (not drafted) · Member actions (`change_password`, `test_ldap_server`) (not drafted) · Collection actions (`save_filters`, `load_filters`) (not drafted) · Abilities (not drafted) · Export and bulk delete concerns (not drafted) · [UserPreference model](#userpreference-model) · SavedFilter model (not drafted) · Layouts and assets (not drafted)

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

## UserPreference model

A user's saved UI preference: one `value` (jsonb) per `name` per user. The model is
`app/models/user_preference.rb` with `Api::UserPreference` (`json_attrs`) and
`RailsAdmin::UserPreference` (navigation); the table comes from
`db/migrate/20250916092441_create_user_preferences.rb`. `ThecoreUiRailsAdminUserConcern`
(`config/initializers/concern_user.rb`) gives `User` `has_many :user_preferences,
dependent: :destroy` and `accepts_nested_attributes_for :user_preferences, allow_destroy: true`,
and hides the association in the User form. The only caller is this gem's export screen: the
`Save Selected Fields as Default` button and the default-fields preload in
`app/assets/javascripts/rails_admin/custom/ui.js.erb` reach the model through the
`general_computation` root action (`lib/root_actions/general_computation.rb`, verbs `upsert` and
`load`), under the name `export_<ModelName>`. No gem or host app outside this ATOM calls it
(searched: this host and its bundle, `vendor/hosts/*`, `vendor/atoms/*`): the hosts only carry the
table in `db/schema.rb`. No guard on an optional constant. The Dummy app has no
`user_preferences` table: the probe (2026-12-12, PostgreSQL) ran the gem's migration first, and the
tests will need the same. Labs data on 2026-12-12: 4 rows in all (MyDeli dev, all `export_*`), no
duplicate `(user_id, name)`; customer production databases not checked.

| id | risk | status | test |
| --- | --- | --- | --- |
| UIRA-001 | data integrity | proposed | |
| UIRA-002 | data integrity | proposed | |
| UIRA-003 | data integrity | proposed | |
| UIRA-004 | data integrity | proposed | |
| UIRA-005 | data integrity | proposed | |
| UIRA-006 | host contract | proposed | existing, not id-named: `test/user_preference_json_attrs_test.rb` |
| UIRA-007 | other | proposed | |
| UIRA-008 | other | proposed | |
| UIRA-009 | other | proposed | |

**Open questions**

1. **UIRA-002, the database does not enforce one name per user (#25).** (a) Add a unique index on
   `[:user_id, :name]` (`if_not_exists: true`); the migration fails if a database already has
   duplicates, and the host repairs them by hand. (b) The same index, but the migration first
   deletes duplicates and keeps the row with the latest `updated_at`. (c) Keep it as it is (#25
   closed as wontfix).
2. **UIRA-001, uniqueness is case-sensitive.** (a) Keep it: names are generated
   (`export_<ModelName>`), never typed by users. (b) Make it case-insensitive (validation and a
   `lower(name)` index).
3. **UIRA-009, saving the export defaults with no field selected fails with a 500.** (a) Refuse it
   cleanly: 422 with `Error saving user preference: Value can't be blank` (the crash is
   `result.errors` called on `false`). (b) Accept it and store `[]`: an empty selection is a valid
   default. (c) Delete the stored preference, so the export screen goes back to no defaults.
4. **UIRA-008, `user_id` comes from the browser.** Whoever may run `general_computation` can read
   and overwrite any user's preference by sending another `user_id` (probe: an admin wrote user 4's
   `export_User`), and the action accepts any model name with `params.permit!`. (a) File a security
   bug now, in the Root actions seam: the action uses `current_user`'s id and accepts only
   `UserPreference`. (b) Leave it to the Root actions seam draft. (c) Intended as written: only
   admins run it, and admins may edit anything.

**UIRA-001 One preference per name per user.** Given user A has `export_User`, when another
`export_User` is validated for user A, then it is invalid with `Name has already been taken`; for
user B it is valid, and `EXPORT_USER` for user A is valid too (case-sensitive).

**UIRA-002 The database allows duplicate names for a user.** Given the table as the migration
creates it (non-unique indexes `index_user_preferences_on_name` and
`index_user_preferences_on_user_id`, nothing unique), when a second `(user A, export_User)` row is
written without validation (`insert_all`, or two concurrent saves that both pass UIRA-001), then
both rows are stored and `UserPreference.where(user_id: A, name: "export_User").first` returns one of
them with no defined order.

**UIRA-003 The name is required.** Given a preference whose name is `nil`, `""` or `" "`, when it
is validated, then it is invalid with `Name can't be blank`.

**UIRA-004 The value is required and stored as JSON.** Given a preference whose value is `nil`,
`[]`, `{}`, `""` or `false`, when it is validated, then it is invalid with `Value can't be blank`.
A value of `0`, `["a"]`, `{"a" => 1}` or `"str"` is valid and reads back unchanged.

**UIRA-005 A preference belongs to a user and goes with them.** Given a preference with no user,
when it is validated, then it is invalid with `User must exist` (and `user_id` is `NOT NULL` with a
foreign key to `users`). When the user is destroyed, then their preferences are destroyed
(`dependent: :destroy`); `User` accepts nested attributes for them with `allow_destroy: true`.

**UIRA-006 API rendering keeps the ApplicationRecord default.** Given an app without
model_driven_api, when `UserPreference` loads, then `UserPreference.json_attrs` is the
ApplicationRecord default merged with `{}` (thecore_backend_commons 3.18.0:
`{methods: [:assets_paths, :rich_content_html]}`) and no `NameError` is raised.

**UIRA-007 Hidden from the RailsAdmin menu.** Given the RailsAdmin config, when the navigation
renders, then `UserPreference` is not listed (`visible false`; label `Registries`, icon
`fa fa-file` if made visible), and the User form does not show the `user_preferences` field.

**UIRA-008 The export screen saves and loads the default fields.** Given a signed-in user who may
run `general_computation`, when the export screen posts `{verb: "upsert", model: "UserPreference",
finders: {user_id: <id>, name: "export_User"}, fields: {value: ["schema_email"]}}` as JSON, then the
response is `200 {"message":"User preference saved"}` and the row is created, or updated in place on
the next save (still one row). A `load` GET with the same finders answers `200` with the row as
`message`, or `404 {"message":"No message"}` when there is none. Both broadcast
`{topic: :general_computation, status:, message:}` on the `messages` channel. In the Dummy app a
non-admin is redirected (`302`) by the ability check.

**UIRA-009 Saving no fields fails with a 500.** Given the export screen with every field unchecked,
when `Save Selected Fields as Default` posts `fields: {value: []}`, then the update fails UIRA-004,
`general_computation` calls `errors` on `false`, and the response is `500` (the browser shows
`Error saving default export fields.`).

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

The UserPreference model seam has no guard (`ThecoreBackendCommons.smart_merge` is in the closure).

Not integrations: `defined?(ThecoreBackgroundJobs)` in `ThecoreUiRailsAdmin.jobs_monitor_path`
(thecore_background_jobs is in the closure, via thecore_backend_commons; the `respond_to?(:monitor_path)`
fallback covers thecore_background_jobs < 3.1). `ThecoreSettings::Setting ... rescue "Thecore"` in
`main_app_name` (thecore_settings is in the closure; the rescue covers a missing table). The
`asset_source` branches of `layouts/rails_admin/_controller_assets.html.erb` mirror RailsAdmin's own
layout for the asset sources RailsAdmin supports (every release/3 host uses `:sprockets`).
`safe_constantize` / `constantize` in `rails_admin_filter_controller_helper.rb` and
`general_computation` resolve a model name given at runtime, not an optional gem.
