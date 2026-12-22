# Architecture

> Moved verbatim from `CLAUDE.md` on 2026-11-11 (entry point, after_initialize wiring hub, per-model concerns, root/member/collection actions, controller concerns, abilities, migrations, locales, ATOM isolation principle). `CLAUDE.md` points here; keep this file accurate whenever the behaviour it describes changes.

## Entry point

`lib/thecore_ui_rails_admin.rb` requires the engine (`lib/thecore_ui_rails_admin/engine.rb`,
a bare `Rails::Engine` subclass with no custom hooks of its own — all wiring happens via
`config/initializers/*.rb`, loaded automatically by Rails' engine boot process).

## `config/initializers/after_initialize.rb` — the wiring hub

This is where most of the gem's runtime behavior actually attaches. The file has two blocks:

- `config.to_prepare` (since 3.14.1; runs at boot, before `after_initialize`, and after every code
  reload in development): `parent_controller=`, the controller concern and `rescue_from` below, and
  the per-model RailsAdmin concerns of the auth/backend-commons models (`Role.include
  ThecoreUiRailsAdminRoleConcern`, ...). A reload rebuilds those controllers and the engines' models
  without them; `to_prepare` puts them back (UIRA-062; #43, #46; same as thecore_ui_commons' UIC-031).
  `parent_controller=` sits here too because the includes load `RailsAdmin::ApplicationController`,
  and a later `parent_controller=` would reload it without them.
  `ThecoreSettings::Setting` is not reloaded (thecore_settings requires it), so an include there is a
  no-op after a reload: `to_prepare` calls `ThecoreUiRailsAdminSettingsConcern.configure_rails_admin`
  to give RailsAdmin, which reset its configuration, the Setting config back.
- `config.after_initialize` (host-app models/`ApplicationController` already loaded): everything
  else.

In order, the two blocks do the following. The first three items are the `to_prepare` block (with the
model concerns, described in their own section); the rest is `after_initialize`.

- Points `RailsAdmin::Config.parent_controller` at `RailsAdminAbstractController`
  (`lib/rails_admin_abstract_controller.rb`) — a plain `ActionController::Base` subclass with
  `rescue_from` handlers for `ActiveRecord::StatementInvalid`/`RecordInvalid`/`RangeError`
  (flashes a friendly message and redirects back to the dashboard instead of a 500 page), plus a
  `before_action` that sets `I18n.locale` from `current_user.locale`.
- Then includes `ConcernRAApplicationController` (`after_sign_in_path_for`, private since 3.14.1 so
  it is not an action of every inheriting controller, UIRA-061, #45) into
  `ApplicationController` and `RailsAdmin::ApplicationController`. The order matters: when
  RailsAdmin's controllers are already loaded, `parent_controller=` removes and reloads
  `RailsAdmin::ApplicationController`/`MainController`, dropping anything included or registered
  before it. `ConcernCommonApplicationController` (thecore_ui_commons) goes into the host's
  `ApplicationController` only, never into RailsAdmin's: its `protect_from_forgery prepend: true`
  (default `:null_session`) would replace RailsAdmin's own `with: :exception` (`test/csrf_test.rb`),
  and its `CanCan::AccessDenied` redirect goes to the main-app root, the sign-in page, where Devise
  bounces a signed-in user on and replaces the message with "already signed in". (Before 3.8.8 the
  include sat before `parent_controller=`, so it never took effect.)
- Then registers `RailsAdminAbstractController#handle_access_denied` for `CanCan::AccessDenied` on
  `RailsAdmin::ApplicationController`: a forbidden action redirects back to the referring page, or
  to the dashboard (always readable, see `Abilities::ThecoreUiRailsAdmin`), with the denial as flash
  alert (`test/access_denied_test.rb`). Without it, every forbidden RailsAdmin URL answered 500.
- After a development code reload (since 3.15.0, UIRA-063/UIRA-064, #48): RailsAdmin's
  `Config.reload!` resets the whole config before the reload and re-runs only the host's
  `config/initializers/rails_admin.rb`. The `to_prepare` block re-applies `parent_controller`, the
  controller concern, `rescue_from` and the model concerns, and then calls
  `ThecoreUiRailsAdmin.reapply_rails_admin_config` (`lib/thecore_ui_rails_admin/rails_admin_config.rb`),
  which does something only after that reset (flag set by an `ActiveSupport::Reloader.before_class_unload`
  hook, armed once boot has finished): it applies `apply_base_rails_admin_config` again (everything
  below up to `Actions.all`), runs every block given to the public hook
  `ThecoreUiRailsAdmin.configure_rails_admin { |config| ... }`, and `load`s again every file already
  required whose path ends in `lib/root_actions/*.rb`, `lib/member_actions/*.rb` or
  `lib/collection_actions/*.rb`, in the order of `$LOADED_FEATURES` (first require), this gem's and
  every other ATOM's: the layout thecore_generators' `thecore:root_action`/`thecore:member_action`
  write, so no ATOM has to change for its actions. RailsAdmin configuration that is not an action file
  goes through `configure_rails_admin`, which runs the block at once and after every reload
  (thecore-example-overrides' `label_methods`); call it from `after_initialize`; blocks are kept by
  source location, so one given again from the same place replaces the earlier (3.15.1). The reapply
  relies on RailsAdmin's own `before_class_unload { RailsAdmin::Config.reload! }` (rails_admin 3.x
  `engine.rb`) having emptied the action list: check it at a RailsAdmin bump. Production and test never reload: they run the boot path
  only, once. An action file must therefore be safe to `load` twice (only `add_action`; a constant
  guarded with `unless defined?`, as `push_notification_test.rb` does).
- The base configuration lives in `ThecoreUiRailsAdmin.apply_base_rails_admin_config`; the
  `after_initialize` block calls it, then requires this gem's action files and marks the boot as done.
- Configures Devise (`authenticate_with`/`current_user_method`) and CanCanCan
  (`authorize_with :cancancan`) as RailsAdmin's auth/authz backends.
- Calls `RailsAdmin::Config::Actions.all` once, before requiring any of this gem's own
  root/member/collection action files below. `RailsAdmin::Config::Actions.add_action`'s
  `@@actions ||= []` means whichever caller touches `@@actions` first decides whether the base
  actions (`Dashboard`, `Index`, `Edit`, ...) ever get registered at all — if a custom
  `add_action` call ran first (possible whenever route drawing for the `rails_admin` engine
  mount is lazy relative to this `after_initialize` block, e.g. outside eager-loaded boot), the
  base actions would be silently skipped for the rest of the process, breaking every
  `edit_path`/`index_path`/... helper call anywhere in the app. This call is a no-op once
  `@@actions` is already initialized, so it's safe regardless of the real boot order elsewhere.
- `RailsAdmin::Config.main_app_name` reads `ThecoreSettings ns: :main, key: :app_name` (falls
  back to `ENV["APP_NAME"]`, then `"Thecore"`, also when blank or unreadable; UIRA-039).
- Excludes ActionText/ActiveStorage/ActionMailbox internal models, plus `UsedToken`
  (`model_driven_api`'s JWT blacklist table) from the RailsAdmin sidebar — `UsedToken` is
  excluded by name (a string), since `model_driven_api` is not a dependency (thecore ADR 0014).
- Excludes `OtpChallenge` (thecore_auth_commons' email one-time codes) by name (#40, UIRA-056).
- Excludes every Solid Queue and Solid Cable model (#24): the names are derived from the
  `solid_queue`/`solid_cable` gems' `app/models` files, the same source RailsAdmin's model list
  comes from, so new Solid Queue models stay hidden; a gem missing from the bundle is skipped.
  The jobs are watched from the `active_job_monitor` root action (Mission Control at `/jobs`).
- Includes `ExportConcern`/`BulkDeleteConcern` into RailsAdmin's own `Export`/`BulkDelete`
  action classes — both add a `visible?` override so the button only shows on `index` when
  there are records to act on (elsewhere it's always visible, so it isn't stripped from the
  global action list during RailsAdmin's own initialization).
- `include`s each hand-written `ThecoreUiRailsAdmin<ModelName>Concern` into its target model:
  `Role`, `User`, `RoleUser`, `PushSubscriber`, `PushMessage`, `Action`, `PermissionRole`,
  `Permission`, `Predicate`, `Target`, `ThecoreSettings::Setting`.
- `require`s the root/member/collection action files (see below) so
  `RailsAdmin::Config::Actions.add_action` actually registers them.

## Per-model RailsAdmin concerns (`config/initializers/concern_*.rb`)

One file per core model, each an `ActiveSupport::Concern` named `ThecoreUiRailsAdmin<Model>Concern`,
with an `included do rails_admin do ... end end` block setting `navigation_label`/
`navigation_icon`, `configure :field do hide/read_only/required end` for field-level tweaks, and
occasionally `parent`/`create`/`update`-scoped overrides; `concern_ldap_server.rb` (#41, UIRA-057,
moved from thecore_auth_commons 3.16.0: admin password field, transport choice, CA certificate) is
included on `LdapServer` like the others (e.g. `concern_user.rb` hides
Devise-internal columns, requires `password`/`password_confirmation` only on `create`, and hides
them on `update`). `concern_settings.rb` carries thecore_settings' whole RailsAdmin config of
`ThecoreSettings::Setting` since 3.10.0 (moved from thecore_settings 3.5.0, ADR 0014 kind A): the
list/edit fields, the namespace scopes, the Secret setting masking (list and export show only
`••••••••` or `-`, SET-007) and the `rails_admin/main/_setting_value.html.erb` edit partial (an
empty password field for a secret, SET-008); its translations (`admin.settings.*`) stay in
thecore_settings. `rails_admin/main/_delete_notice.html.erb` overrides RailsAdmin's delete notice (delete and bulk
delete pages, UIRA-059): related items grouped by their association's `dependent` (deleted, blocking the
deletion, kept unlinked; no `dependent` and `through` not listed), headings `admin.delete_notice.*` and
the page heading `admin.form.all_of_the_following_related_items_will_be_deleted` overridden in
`config/locales/{en,it}.thecore_ui_ra.yml`. On `create`, `password` also brings its own `help`
(`ThecoreUiRailsAdminUserConcern.password_help`, from `User.password_length`): Devise 5
declares the length limits as Procs, which RailsAdmin's `generic_help` compares with
Integers, so the default help made the create form answer 500. These are hand-written,
model-specific concerns — the pattern every ATOM/host model in the ecosystem follows for
models that need real field-level configuration (see ADR 0001 in the host app's
`vendor/external/thecore/docs/adr/`).

## Root actions (`lib/root_actions/`)

Registered via `RailsAdmin::Config::Actions.add_action "<name>", :base, :root`, each with its own
`controller do proc do ... end end` block (re-evaluated on every request):

- **`general_computation.rb`** — the export screen's JSON backend for its default fields
  (`ui.js.erb`): `upsert` (POST) and `load` (GET) of the signed-in user's own `UserPreference`
  named `export_<ModelName>`, writing only `value`; any other model answers `403`, an unknown verb
  `400`, other HTTP methods are not routed (UIRA-008, UIRA-011, UIRA-012, #26). An empty selection
  deletes the preference; a failed save answers `422`, `fields`/`finders` that are not objects or a
  `finders[name]` that is not text `400` (UIRA-009, UIRA-051, UIRA-052, #27). The result is broadcast, topic `:general_computation`, only to the requesting
  user through `GeneralComputationChannel` (`app/channels/`, `stream_for current_user`; UIRA-050,
  #39), never on the shared `"messages"` room. `GeneralComputationChannel` subclasses the host's
  `ApplicationCable::Channel` and relies on its connection's `identified_by :current_user`
  (thecore_backend_commons' `CableConnectionConcern`): a host without them fails at eager load. Hidden
  from the sidebar/navigation (`show_in_sidebar false`).
- **`active_job_monitor.rb`** — "Jobs": embeds the background jobs monitor in an iframe, at `ThecoreUiRailsAdmin.jobs_monitor_path` (= `ThecoreBackgroundJobs.monitor_path`, Mission Control at `/jobs`, thecore_background_jobs >= 3.1.0; with an older thecore_background_jobs lacking that method, `RAILS_RELATIVE_URL_ROOT` + `/jobs`). No hard dependency on thecore_background_jobs 3.1.
- **`push_notification_test.rb`** — lets an admin pick one or more active `PushSubscriber`
  records (filterable by email, with a `LARGE_SUBSCRIBER_THRESHOLD = 10` UX cutoff between an
  inline checkbox list and a search box) and fire a real test `PushMessage` via
  `ThecoreBackendCommons::PushNotificationService.dispatch` — see `docs/agents/web-push.md` in
  `thecore_backend_commons` and `docs/agents/custom-actions.md` in `model_driven_api` for the full VAPID flow this
  exercises. A posted id of an expired subscriber is ignored (UIRA-017, #28).

## Member/collection actions (`lib/member_actions/`, `lib/collection_actions/`)

- **`change_password.rb`** (member) — visible only when `bindings[:object].is_a?(::User)`;
  `PATCH` updates `password`/`password_confirmation` via the standard `User#update` (so Devise's
  own validations apply, including any host-app customizations like `thecore_auth_commons`'s
  complexity regex). On success, flashes `admin.actions.change_password.success` and redirects
  to the model's `index_path` (unchanged); an admin changing their own password stays signed in
  (`bypass_sign_in`, UIRA-029, #33). Anything but two strings counts as blank fields (UIRA-055).
  On failure it does **not** redirect — it sets
  `flash.now[:error]` and re-renders `change_password` with `status: :not_acceptable`, the same
  render-in-place pattern RailsAdmin's own `handle_save_error` uses for `edit`/`new` (see ADR
  [0001](../adr/0001-change-password-error-rendering-is-hand-rolled.md) for why this action
  hand-rolls the error/field-highlighting markup instead of reusing RailsAdmin's field-generation
  helpers). Unlike `handle_save_error`, `admin.actions.change_password.error` is a **fixed,
  generic** message ("Warning! Please correct the highlighted field(s) below.") rather than a
  list of `@object.errors.full_messages` — this form only ever has the two password fields, both
  already showing their own errors inline (below), so repeating the exact same message a second
  time in the flash banner produced a visibly duplicated error on screen; a bug reported after
  the first release of this feature. The view (`app/views/rails_admin/main/change_password.html.erb`) shows a password
  requirements disclaimer above the form (`admin.actions.change_password.requirements`,
  localized in `config/locales/{en,it}.thecore_ui_ra.yml`, interpolating `User.password_length.min`
  so the stated minimum always matches whatever the host app's `User` model actually configures —
  this gem never hardcodes or re-derives that value itself) and highlights `password`/
  `password_confirmation` field errors with the same `error`/`has-error`/`help-inline text-danger`
  classes `RailsAdmin::FormBuilder` uses on ordinary `edit`/`new` forms. The two password fields
  are never repopulated with a submitted value, on success or failure, for either field.
- **`test_ldap_server.rb`** (member) — shows the outcome of `LdapServer#test_connection`
  (thecore_auth_commons >= 3.6.5): success only when the admin bind worked, otherwise danger with
  `admin.actions.test_ldap_server.error` and the reason (no admin credentials, refused bind,
  unreachable host). The optional user check (XHR POST with email/password) runs only after a
  successful server test; a `Net::LDAP::Error` or `SystemCallError` (net-ldap's bare
  `Errno::ECONNREFUSED`) there is rescued, anything else is not
  (thecore_ui_rails_admin#17, `test/member_actions/test_ldap_server_test.rb`).
- **`import_ldap_users.rb`** (collection, LdapServer only) — a confirm page, then a POST that
  enqueues thecore_auth_commons' `BackgroundLdapImportJob` and redirects (303) to the servers list
  (#42, UIRA-058); any other model answers 404.
- **`save_filters.rb`/`load_filters.rb`** (collection) — persist/restore a RailsAdmin index
  filter set per user/model (`SavedFilter`). `save_filters` takes the filters from the Referer's
  query string; without one (no Referer, a malformed one, or a list with no filters) GET and POST
  both redirect back to the list with the `admin.actions.save_filters.nothing_to_save` notice
  (MyApp private ticket 6256, `test/collection_actions/save_filters_test.rb`). A saved filter belongs to
  the user who saved it; `load_filters` lists the user's own plus the ownerless (shared, older)
  ones, and deletes only a user's own, a shared one only for an admin (`SavedFilter.visible_to`,
  `.deletable_by`; UIRA-019, UIRA-053, UIRA-054, #30). `load_filters` finds the current abstract
  model's filters (namespaced models included) and deletes only on a DELETE, only within that model
  (UIRA-025, UIRA-026, #32).

## Controller concerns

- **`ConcernRAApplicationController`** (`concern_r_a_application_controller.rb`) — overrides
  `after_sign_in_path_for`: sets `I18n.locale` from the signed-in user's `locale` field (if
  present), then sends every user back to the page they asked for before signing in
  (`stored_location_for(resource)`, UIRA-038, #37). With none stored it picks the first `:root`
  action the user `can? :read`, optionally overridden by `ThecoreSettings ns: :main, key:
  :after_sign_in_redirect_to_root_action` when that action is in the user's allowed set. Signs
  the user back out (with a flash alert) if no root action is authorized at all — rather than
  leaving them on a broken RailsAdmin dashboard they can't use.
- **`ExportConcern`/`BulkDeleteConcern`** (`concern_export.rb`/`concern_bulk_delete.rb`) — see
  above; both override `visible?` identically (records-present-on-index check).

## Abilities (`config/initializers/abilities.rb`, `config/initializers/final_abilities.rb`)

`Abilities::ThecoreUiRailsAdmin` — a CanCanCan ability class granting `can :access, :rails_admin`
and `can :read, :dashboard` to every user (nil-safe: no user still gets these two); a role
permission may override them.

`FinalAbilities::ThecoreUiRailsAdmin` — denies `create`/`destroy`/`show` on
`ThecoreSettings::Setting` and `create`/`destroy`/`update`/`edit`/`show` on `Action` to everyone.
thecore_auth_commons (>= 3.15.0) merges `FinalAbilities::*` after the database role permissions, so
no role lifts these rules (UIRA-033, #36) — settings/actions are meant to be seeded/managed outside
the admin UI, not edited freely through it. With thecore_auth_commons' self-editable User attributes
registered (>= 3.18.0, AUTH-098), it also denies a non-admin `edit` of their own User: RailsAdmin's
edit form does not check attributes, while the API update (`:update`, checked per attribute by
model_driven_api 3.26.0) stays (UIRA-060).

## Migrations (`config/initializers/add_to_db_migrations.rb`)

Appends `db/migrate` to `Rails.application.config.paths['db/migrate']` so the host app picks up
this engine's migrations: the `saved_filters` table (save/load-filters collection actions) and the
`user_preferences` table (the export screen's default fields), with a unique index on
`[user_id, name]` that deletes existing duplicates first, keeping the latest (UIRA-002, #25).
`test/user_preference_test.rb` builds `user_preferences` with these migrations inside each test's
transaction, since the Dummy app has no such table.

## Locales

`config/locales/{en,it}.thecore_ui_ra.yml` — English/Italian translations for RailsAdmin action
labels, error messages, and the `admin.registries.label`/`admin.settings.label` navigation
group keys referenced throughout the concerns above.

## ATOM isolation principle

Like `thecore_backend_commons`, this gem never assumes a specific model's *domain* logic — it
only injects RailsAdmin configuration onto models defined elsewhere (the host app,
`thecore_auth_commons`, `thecore_backend_commons`). The per-model concerns above are the
RailsAdmin half of the same downstream-injection pattern `thecore_backend_commons`'s
`docs/agents/web-push.md` documents for `PushSubscriber`/`PushMessage` (`model_driven_api` injects `json_attrs`,
this gem injects `rails_admin` config, each from its own `after_initialize`/`to_prepare` hook —
neither gem depends on the other beyond the shared `thecore_backend_commons` registry).
