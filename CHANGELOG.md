# Changelog

## [Unreleased]

### Changed
- The gemspec pins the Thecore ATOMs only as `~> MAJOR.MINOR`, the one form the ATOM CI line's pin check accepts (thecore#54).

## [3.15.1] - 2026-12-22

### Fixed
- `ThecoreUiRailsAdmin.configure_rails_admin` keeps blocks by the place they were given from: one given again from the same place (a loop, code that runs again) replaces the earlier instead of piling up, so after a development reload it runs once (UIRA-064). The reload helpers are private; docs say to call the hook from `after_initialize`.

## [3.15.0] - 2026-12-22

### Fixed
- In development a code reload no longer leaves RailsAdmin without its configuration until the server restarts (UIRA-063, [#48](https://github.com/gabrieletassoni/thecore_ui_rails_admin/issues/48)): RailsAdmin resets it before every reload and loads only the host's `config/initializers/rails_admin.rb`, so `authorize_with :cancancan`, `authenticate_with`, the excluded models, the app name and every custom action were gone. After a reload the base configuration is applied again and every action file already required by any ATOM (`lib/root_actions`, `lib/member_actions`, `lib/collection_actions`) is loaded again, in its original order: no ATOM has to change. Production and test, which never reload, run the boot path as before.

### Added
- `ThecoreUiRailsAdmin.configure_rails_admin { |config| ... }`: a block with RailsAdmin configuration that is not an action file, run at once and again after every development code reload (UIRA-064). thecore-example-overrides uses it for its `label_methods`.

## [3.14.1] - 2026-12-22

### Fixed
- `after_sign_in_path_for` is private: it was an action method of every controller inheriting the host's `ApplicationController` (`InfoController` included) and of RailsAdmin's (UIRA-061, [#45](https://github.com/gabrieletassoni/thecore_ui_rails_admin/issues/45), pair of thecore_ui_commons UIC-029). Signing in lands where it did (UIRA-038).
- In development a code reload no longer drops `ConcernRAApplicationController` from `ApplicationController` and `RailsAdmin::ApplicationController`, nor the RailsAdmin concerns of the auth models (labels, fields, write-only passwords, visibility): they are included in `config.to_prepare`, at boot and after every reload, together with `parent_controller=`; `ThecoreSettings::Setting`, which is not reloaded, gets its RailsAdmin configuration (Secret masking included) back from `ThecoreUiRailsAdminSettingsConcern.configure_rails_admin` (UIRA-062, [#43](https://github.com/gabrieletassoni/thecore_ui_rails_admin/issues/43), [#46](https://github.com/gabrieletassoni/thecore_ui_rails_admin/issues/46)). Before it, after a reload a user who signed in landed back on the sign-in page until the server restarted. Production never reloads.

## [3.14.0] - 2026-12-15

### Fixed
- RailsAdmin's delete page tells what happens to each related item (UIRA-059, [#47](https://github.com/gabrieletassoni/thecore_ui_rails_admin/issues/47)): deleted with it (`dependent: :destroy`/`:delete*`), blocking the deletion (`:restrict_with_*`, under a warning), or kept and unlinked (`:nullify`); others are not listed. Before it every child was listed as "may be deleted or orphaned", so a printer looked like it would go with its print template, whose deletion is in fact refused.

### Added
- With thecore_auth_commons' self-editable User attributes registered (AUTH-098), a non-admin cannot open RailsAdmin's edit form of their own User, which does not check attributes; the API (model_driven_api 3.26.0) and change_password stay (UIRA-060). Requires thecore_auth_commons >= 3.18.0.

## [3.13.1] - 2026-12-14

### Fixed
- The Jobs page (`active_job_monitor`) grows its iframe with the framed page, also after a tab change inside Mission Control (Turbo Drive fires no iframe load event): a longer tab, such as Failed jobs, was cut off below its tabs (UIRA-013).

## [3.13.0] - 2026-12-12

### Changed
- `PushMessage` and `PushSubscriber` are hidden from the RailsAdmin menu: technical tables (#44, UIRA-044). Log tables show only to admins through thecore_auth_commons 3.17.0 (AUTH-097).

## [3.12.0] - 2026-12-12

Requires **thecore_auth_commons >= 3.16.0**: update both together.

### Added
- **LdapServer's RailsAdmin configuration** (#41, UIRA-057), moved from thecore_auth_commons: Settings menu, `admin_password` as a password field, the new `transport` choice with translated labels and the `ca_certificate` text area; `use_ssl` hidden.
- **"Import LDAP users" action** on the LDAP servers list (#42, UIRA-058): enqueues `BackgroundLdapImportJob` now (admins).

### Changed
- `OtpChallenge` is hidden from RailsAdmin (#40, UIRA-056).
- User: the OAuth identity (`oauth_provider`, `oauth_uid`) is hidden, `admin_granted_by_ldap` and `locked_by_ldap` are read-only (UIRA-042).

## [3.11.0] - 2026-12-12

### Removed
- **The unregistered `import_users_from_ldap` member action** (#35): its `require` had been commented out, so it never reached the UI; its file, view, assets, precompile entry and locale keys are gone. `BackgroundLdapImportJob` stays in thecore_auth_commons.

### Fixed
- **Security: no role permission lifts the Settings and Action restrictions** (#36, UIRA-033): they were applied before the database role permissions, so a role with `can manage all` (or any `can` on them) could create, show and destroy Settings and edit, show, destroy and create Actions. They are now `FinalAbilities::ThecoreUiRailsAdmin`, merged after the role permissions; `create Action` is now refused to role users too, not only to admins. **Requires thecore_auth_commons >= 3.15.0.** Hosts whose roles deliberately granted these lose them.
- **Security: the RailsAdmin page script no longer logs the URL to the console** (#38, UIRA-048): every page wrote the current URL's parts, username and password included, plus every query parameter, to the browser console. The script's behaviour is otherwise unchanged.
- **After signing in every user returns to the page they asked for** (#37, UIRA-038): only users with `manage all` did (`can?` had its arguments swapped), so a role user who opened a deep link always landed on the dashboard. Hosts whose role users relied on landing on the dashboard or on `main.after_sign_in_redirect_to_root_action` after a deep link now get the deep link; with nothing stored nothing changes.
- **The RailsAdmin app name falls back to "Thecore"** (#37, UIRA-039) when neither the `main.app_name` setting nor `APP_NAME` is set; it was blank. An unreadable setting now falls back to `APP_NAME` first.
- **Changing your own password keeps you signed in** (#33, UIRA-029): Devise rotated the session, so the next page asked to sign in again; now the admin stays signed in. A malformed PATCH (no `user`, a `user` string, no password, a password that is not text) re-renders the form with `406` instead of a `500` or a false success (UIRA-055).
- **Load filters works on namespaced models and deletes only by DELETE** (#32, UIRA-025, UIRA-026): a model like `thecore_settings~setting` listed no saved filter (and would have linked the wrong list); now it lists and opens them like `user`. A plain GET with `id_to_delete` deleted the filter, of any model; now only a DELETE deletes, and only a filter of the current model (another model's answers 404). After a delete the page redirects (303) to the load page with `Filter deleted!`: the old 200 answer is refused by Turbo, so the list did not refresh.
- **Security: saved filters belong to their user** (#30, UIRA-019, UIRA-053, UIRA-054). Filters were saved without an owner, so every user allowed to load filters saw and could delete everyone's. Now saving records the user as owner; the load page lists the user's own filters plus the existing ownerless ones (kept as shared); a user deletes only their own, a shared one only an admin. Any other delete answers 404. Existing filters stay visible to everyone.
- **A saved filter needs its model** (#29, UIRA-018): the validation named the old `model_name` column, which since its rename to `abstract_model_name` read ActiveRecord's always-present model name, so a filter without a model was valid. Saving from the UI is unchanged.
- **The push test sends only to active subscribers** (#28, UIRA-017): a posted id of an expired subscriber was sent to and counted; it is now ignored.
- **Security: `general_computation` results go only to the requesting user** (#39, UIRA-050). They were broadcast on the shared Action Cable `messages` room, which every signed-in client hears; now they go through the new `GeneralComputationChannel` (`stream_for current_user`). A frontend that wants them subscribes to `GeneralComputationChannel`; nothing in the Thecore gems listened to the old topic.
- **Saving export defaults with no field selected clears them** (#27, UIRA-009): it answered `500`; now the user's `export_<Model>` preference is deleted and the answer is `200`. A failed save (also no name) answers `422` with the validation messages (UIRA-051), and `fields`/`finders` that are not objects or a name that is not text answer `400` (UIRA-052), never `500`.
- **The LDAP server test shows the user's DN as written** (#34, UIRA-031): a DN with `'`, `&`, `<`, `>` or `"` was shown with literal HTML entities (`cn=O&#39;Brien`). The DN and attributes now reach the page as JSON data inserted as text, and a DN that is not valid UTF-8 no longer answers 500.
- **Security: the Save filters preview escapes what it shows** (#31, UIRA-023). The preview is built from the Referer's query string, which any page linking to `/app/<model>/save_filters` controls, and was rendered as raw HTML (reflected XSS). Field names, operators and values are now escaped; the readable preview is unchanged.
- **Security: `general_computation` reads and writes only the signed-in user's own `UserPreference`** (#26, UIRA-008, UIRA-011, UIRA-012). Before, it upserted any model the request named with every attribute (`params.permit!`), and took `user_id` from the browser: any user allowed to run it could change other users' records, an admin could even turn off an admin flag. Now any other model answers `403`, only `value` is written, the request's `user_id` is ignored, an unknown verb answers `400`, and only GET and POST are routed. The export screen works as before.
- **One preference per name per user, enforced by the database** (#25, UIRA-002): a new migration deletes duplicate `user_preferences` rows for the same `user_id` and `name`, keeping the most recently updated one, then adds a unique index on `[user_id, name]` (`if_not_exists`). Run `db:migrate` on the host.

## [3.10.1] - 2026-12-11

### Changed
- **The Setting edit partial no longer offers the `html`, `code` and `simple_format_raw` editors** (thecore_settings#41): thecore_settings 3.7.0 removed those kinds, which returned markup unchanged and html-safe. The gemspec now requires `thecore_settings >= 3.7.0`, so the two update together. `sanitize_code` keeps the code editor, `sanitized` and `sanitize` the HTML text area, `text` and `simple_format` the plain text area. No release/3 host stored a setting of those kinds.

## [3.10.0] - 2026-12-10

### Added
- **thecore_settings' RailsAdmin config of `ThecoreSettings::Setting` lives here** (#23, thecore ADR 0014 kind A): the list/edit fields, the namespace scopes, the Secret setting masking (list and export show only `••••••••` or `-`, SET-007) and the `rails_admin/main/_setting_value.html.erb` edit partial (an empty password field for a secret, SET-008), in `ThecoreUiRailsAdminSettingsConcern`, with tests. thecore_settings 3.5.0 dropped them: the gemspec now requires `thecore_settings >= 3.5.0`, so the two always update together.

### Changed
- **On the ATOM test standard** (#23): CI is the thin caller of the ATOM CI line `atom-ci/v3` (lint frozen on 2026-12-10, Dummy app tests on PostgreSQL with a coverage floor, gem SBOM on the GitHub release, brakeman, bundler-audit, blocking licence gate); `rake test` replaces `bin/test`; the gemspec requires `rails >= 8.1, < 8.2`, the Gemfile no longer pins Rails 7.2; `docs/BEHAVIOUR_INVENTORY.md` classifies the optional integrations.
- **MIT declared** (#20): `spec.license = "MIT"`, and the gem packages `LICENSE` (it listed a missing `MIT-LICENSE`).
- `UsedToken` (model_driven_api) is excluded from RailsAdmin by name, without probing the constant: same result, no boot message when model_driven_api is absent.

## [3.9.1] - 2026-12-10

### Changed
- **Solid Queue and Solid Cable models are hidden from RailsAdmin** (#24). `SolidQueue::Job`, the execution, process, pause, semaphore, recurring and batch tables and `SolidCable::Message` are internals of the job queue and of Action Cable: editing them row by row could break the queue. The jobs are watched from the "Jobs" action (Mission Control at `/jobs`). The list comes from the gems' `app/models`, so models added by later Solid Queue releases stay hidden too; nothing changes when the gems are not in the bundle.

## [3.9.0] - 2026-12-04

### Changed
- **`active_job_monitor` opens the jobs monitor at `/jobs`, not `/sidekiq`** (#22). The iframe points at `ThecoreUiRailsAdmin.jobs_monitor_path`: `ThecoreBackgroundJobs.monitor_path` (Mission Control, thecore_background_jobs >= 3.1.0, Solid Queue per thecore ADR 0017), or, with an older thecore_background_jobs that lacks it, `RAILS_RELATIVE_URL_ROOT` + `/jobs`. The action is labelled "Jobs" (en) / "Job" (it) instead of "Service Monitoring" / "Monitoraggio Servizi".
- Test harness: `THECORE_UI_RA_TEST_DB` names the test database (default `thecore_ui_rails_admin_test`), so parallel runs can each use their own.

## [3.8.11] - 2026-11-24

### Fixed
- **`test_ldap_server` reports the real outcome** (#17). It answered 500 for a server without admin credentials or with an unreachable host (unresolvable or refusing the connection), and showed success for a wrong admin password. It now shows success only when the admin bind worked, otherwise a danger status with the reason ("The LDAP server test failed: …", en + it). The user check (XHR POST) runs only after a successful server test, and a `Net::LDAP::Error` or `SystemCallError` during it is rescued. Requires thecore_auth_commons >= 3.6.5 (`LdapServer#test_connection` result).

## [3.8.10] - 2026-11-24

### Fixed
- `save_filters` answered 500 when the request had no Referer header (bare URL, new tab, privacy settings): it reads the filters from the Referer's query string. Without a Referer, with a malformed one, or with one that carries no filters, GET and POST now redirect back to the list with a notice ("There are no filters to save") and create nothing. With a filtered Referer the behaviour is unchanged (MyApp private ticket 6256).

## [3.8.7] - 2026-10-28

### Fixed
- Creating a `User` from RailsAdmin answered 500 (`comparison of Integer with Proc failed`) since Devise 5, which declares the password length limits as Procs that RailsAdmin's generic field help compares with Integers. The `create` form's `password` field now brings its own `help`, with the same text as before ("Required. Length of 8-128."), read from `User.password_length` on every render. Editing a user and `change_password` were not affected.

## [3.8.6] - 2026-09-24

### Changed
- No reference to `model_driven_api` any more: `Api::UserPreference` uses `ThecoreBackendCommons.smart_merge` (thecore_backend_commons >= 3.8), and the empty `Endpoints::UserPreference` was removed.

## [3.8.5] - 2026-09-18

### Fixed
- The remaining six hand-written Actions (`active_job_monitor`, `general_computation`, `push_notification_test`, `change_password`, `test_ldap_server`, `import_users_from_ldap`) retrofitted to match `thecore:root_action`/`thecore:member_action`'s companion-file conventions, same shape as `save_filters`/`load_filters` in 3.8.4. `rails thecore:check_practices` now reports 0 violations for the whole gem. No behavioral change to any action's actual functionality.

## [3.8.4] - 2026-09-18

### Fixed
- `save_filters`/`load_filters` collection actions retrofitted to match `thecore:collection_action`'s companion-file conventions (`thecore_generators` >= 3.9.0), so `rails thecore:check_practices` reports them as conformant. Fixes a real bug found in the process: `save_filters.rb`'s controller called `render :save_filter` (singular), targeting a view now correctly renamed to `save_filters.html.erb` to match the action name.

## [3.8.3] - 2026-09-08

### Fixed
- Pinned `json < 3.0` in the dev `Gemfile` — json 3.0+ turns ActiveSupport's `quirks_mode:` `JSON.generate` option into a hard `ArgumentError` under Rails 7.2 (test/dev tooling only, does not affect the published gem).

## [3.8.0] - 2026-09-02

### Added
- **`ThecoreUiRailsAdminDefaultNavigationConcern`** (`config/initializers/concern_default_navigation.rb`) — gives every `ApplicationRecord` subclass a default `navigation_label`/`navigation_icon` in RailsAdmin with no explicit `RailsAdmin::ModelName` concern required, registered into `ThecoreBackendCommons::DefaultModuleRegistry` (requires `thecore_backend_commons ~> 3.5`). Field-level config (`hide`, `sticky`, custom `list`/`edit` blocks) is never defaulted — a model with its own concern is unaffected. See `docs/agents/default-navigation.md` for the RailsAdmin deferred-block override mechanics.

### Fixed
- The dummy test app's boot had never previously completed against a full `Bundler.require` — fixed alongside the above (config.assets stub, ModelDrivenApi.smart_merge stub, preloaded dummy Ability/User models). See `docs/agents/test-infrastructure.md`.

## [3.7.0] - 2026-06-30

### Changed
- **`push_notification_test` root action** — improved subscriber load/filter strategy for large datasets:
  - `@subscriber_emails` populated via `pluck(:email)` (strings only) for a native HTML `<datalist>` autocomplete on the email search input — no full AR objects loaded.
  - Initial state shows active subscriber count (`PushSubscriber.active.count`) + localized disclaimer instead of loading all subscribers.
  - Filter via GET (`params[:q]` → `ILIKE` query) — page loads with filtered checkboxes; empty before any search.
  - Two separate forms: GET for filtering, POST for sending.
  - JS confirm alert when > 10 subscribers selected (`LARGE_SUBSCRIBER_THRESHOLD = 10`), message localized in en/it.
  - New i18n keys added under `admin.actions.push_notification_test` in both `en.thecore_ui_ra.yml` and `it.thecore_ui_ra.yml`.

## [3.5.10] - 2026-06-16

### Added
- `push_notification_test` RailsAdmin root action: lets admins send test Web Push notifications to selected active `PushSubscriber` records.
  - GET renders a form with a multi-select checkbox list of all active subscribers (from `PushSubscriber.active`) and fields for title (required), body (required), url (optional), icon (optional).
  - POST validates that title is present; on success creates a `PushMessage` per selected subscriber and calls `ThecoreBackendCommons::PushNotificationService.dispatch`; redirects with a flash success message. On blank title, re-renders the form with a flash error and HTTP 422.
  - View: `app/views/rails_admin/main/push_notification_test.html.erb`
  - Action file: `lib/root_actions/push_notification_test.rb`
  - Registered in `config/initializers/after_initialize.rb`
