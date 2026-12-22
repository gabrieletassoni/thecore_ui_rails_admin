# Behaviour inventory: thecore_ui_rails_admin

- **ATOM**: thecore_ui_rails_admin, release line 3 (3.15.1)
- **Last full audit**: 2026-12-12
- **Seams**: [Settings RailsAdmin config](#settings-railsadmin-config) · [Wiring hub](#wiring-hub) · [Per-model RailsAdmin concerns and default navigation](#per-model-railsadmin-concerns-and-default-navigation) · [Root actions](#root-actions) · [Member actions](#member-actions) · [Collection actions](#collection-actions) · [Abilities](#abilities) · [Export and bulk delete concerns](#export-and-bulk-delete-concerns) · [UserPreference model](#userpreference-model) · [SavedFilter model](#savedfilter-model) · [Layouts and assets](#layouts-and-assets)

The functional description of this ATOM and its test backlog (thecore ADR 0013). Entries are
drafted and confirmed seam by seam with the `behaviour-inventory` skill (thecore-skills plugin);
only `confirmed` entries drive `/tdd`, and test names start with the entry id (prefix `UIRA-`,
confirmed 2026-12-12; the entries moved from thecore_settings keep their `SET-` ids).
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
`db/migrate/20250916092441_create_user_preferences.rb`, its unique index on `[user_id, name]` from
`20261212000001_add_unique_index_to_user_preferences.rb`. `ThecoreUiRailsAdminUserConcern`
(`config/initializers/concern_user.rb`) gives `User` `has_many :user_preferences,
dependent: :destroy` and `accepts_nested_attributes_for :user_preferences, allow_destroy: true`,
and hides the association in the User form. The only caller is this gem's export screen: the
`Save Selected Fields as Default` button and the default-fields preload in
`app/assets/javascripts/rails_admin/custom/ui.js.erb` reach the model through the
`general_computation` root action (`lib/root_actions/general_computation.rb`, verbs `upsert` and
`load`), under the name `export_<ModelName>`. No gem or host app outside this ATOM calls it
(searched: this host and its bundle, `vendor/hosts/*`, `vendor/atoms/*`): the hosts only carry the
table in `db/schema.rb`. No guard on an optional constant. The Dummy app has no
`user_preferences` table: the tests build it with the gem's migrations inside each test's transaction
(`docs/agents/test-infrastructure.md`). Labs data on 2026-12-12: 4 rows in all (MyDeli dev, all `export_*`), no
duplicate `(user_id, name)`; customer production databases not checked.

| id | risk | status | test |
| --- | --- | --- | --- |
| UIRA-001 | data integrity | confirmed | |
| UIRA-002 | data integrity | confirmed | `test/user_preference_test.rb` |
| UIRA-003 | data integrity | confirmed | |
| UIRA-004 | data integrity | confirmed | |
| UIRA-005 | data integrity | confirmed | |
| UIRA-006 | host contract | confirmed | existing, not id-named: `test/user_preference_json_attrs_test.rb` |
| UIRA-007 | other | confirmed | |
| UIRA-008 | security | confirmed | `test/root_actions/general_computation_test.rb` |
| UIRA-009 | other | confirmed | `test/root_actions/general_computation_upsert_test.rb` |
| UIRA-051 | other | confirmed | `test/root_actions/general_computation_upsert_test.rb` |
| UIRA-052 | other | confirmed | `test/root_actions/general_computation_upsert_test.rb` |

**UIRA-001 One preference per name per user.** Given user A has `export_User`, when another
`export_User` is validated for user A, then it is invalid with `Name has already been taken`; for
user B it is valid, and `EXPORT_USER` for user A is valid too (case-sensitive).

**UIRA-002 The database allows only one row per name per user.** Given the unique index, when a
second `(user A, export_User)` row is written past the validation (`save(validate: false)`, or two
concurrent saves that both pass UIRA-001), then the database refuses it with
`ActiveRecord::RecordNotUnique`; user B may still store `export_User`. Given duplicate `(user_id, name)`
rows stored before the index, when the migration runs, then only the row with the latest `updated_at`
of each user and name remains (the highest id when `updated_at` ties), and other users' rows and other
names are untouched. Given the index already exists, when the migration runs again, then it changes
nothing and raises nothing. Fixed in 3.11.0
([#25](https://github.com/gabrieletassoni/thecore_ui_rails_admin/issues/25)): before it, only the
non-unique indexes on `name` and on `user_id` existed, so concurrent saves stored both rows and
`where(user_id:, name:).first` returned one of them with no defined order.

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

**UIRA-008 The export screen saves and loads the current user's default fields.** Given a signed-in
user who may run `general_computation`, when the export screen posts `{verb: "upsert", model:
"UserPreference", finders: {name: "export_User"}, fields: {value: ["schema_email"]}}` as JSON, then the
response is `200 {"message":"User preference saved"}` and that user's row is created, or updated in place
on the next save (still one row). Only `value` is written, and a `user_id` in `finders` or `fields` is
ignored: the row is always the signed-in user's. A `load` GET with the same finders answers `200` with
the signed-in user's row as `message`, or `404 {"message":"No message"}` when they have none, even if
another user has one. Both broadcast their result to the signed-in user only (UIRA-050). In the Dummy
app a non-admin is redirected (`302`) by the ability check. Fixed after
3.10.1 ([#26](https://github.com/gabrieletassoni/thecore_ui_rails_admin/issues/26)): before it, the request's `user_id` and every field were used as sent, so the caller
could read and overwrite another user's preference.

**UIRA-009 Saving no fields clears the defaults.** Given the export screen with every field unchecked,
when `Save Selected Fields as Default` posts `fields: {value: []}` (or `[null]`, which Rails reads as
`[]`) with `finders[name]` `export_User`, then the signed-in user's `export_User` preference is deleted
(another user's stays) and the answer is `200 {"message":"User preference saved"}`, also when there
was none. Fixed in 3.11.0 ([#27](https://github.com/gabrieletassoni/thecore_ui_rails_admin/issues/27)):
before it, the answer was `500` (the browser showed `Error saving default export fields.`).

**UIRA-051 A failed save answers 422.** Given a signed-in admin, when an upsert carries a `value` that
is not a list or holds an object, no `fields`, or no `finders[name]` (also with `value: []`), then the
answer is `422 {"message":"Error saving user preference: <messages>"}` (`Value can't be blank`,
`Name can't be blank`) and nothing is written or deleted. Fixed in 3.11.0
([#27](https://github.com/gabrieletassoni/thecore_ui_rails_admin/issues/27)): before it, each answered
`500`, and a `value: []` without a name would have deleted rows.

**UIRA-052 A malformed request answers 400.** Given a signed-in admin, when an upsert or a load sends
`fields` or `finders` that are not an object, or a `finders[name]` that is not text (`{a: 1}`), then
the answer is `400 {"message":"Malformed request"}` and nothing is read or written. Fixed in 3.11.0
([#27](https://github.com/gabrieletassoni/thecore_ui_rails_admin/issues/27)): before it, each answered
`500`.

## Root actions

The three RailsAdmin root actions this gem adds, required from `config/initializers/after_initialize.rb`
after `RailsAdmin::Config::Actions.all`: `general_computation` (`lib/root_actions/general_computation.rb`,
GET/POST, not in the sidebar), `active_job_monitor`
(`lib/root_actions/active_job_monitor.rb`, GET, sidebar "Jobs") and `push_notification_test`
(`lib/root_actions/push_notification_test.rb`, GET/POST, sidebar "Test Push Notification"), with their
views in `app/views/rails_admin/main/`, companion assets in `app/assets/{javascripts,stylesheets}/rails_admin/actions/`
and labels in `config/locales/{en,it}.thecore_ui_ra.yml`. `ThecoreUiRailsAdmin.jobs_monitor_path`
(`lib/thecore_ui_rails_admin.rb`) feeds the monitor. The `general_computation` JSON verbs used by the
export screen are UserPreference entries (UIRA-008, UIRA-009); its companion JS is inert by design
(#9), and `active_job_monitor`'s controller only prints `Loading Active Job Monitor Controller` to stdout
(internal). The push action stores `PushMessage`s and calls
`ThecoreBackendCommons::PushNotificationService.dispatch` (thecore_backend_commons, in the closure);
a selection above `LARGE_SUBSCRIBER_THRESHOLD` (10, a top-level constant) asks the browser for a
`confirm` before posting. No gem or host app outside this ATOM calls these actions (searched: MyTask IMAS
and its bundle, `vendor/hosts/*`, `vendor/atoms/*`). Probed 2026-12-12 in the Dummy app on PostgreSQL,
with the push tables from thecore_backend_commons 3.18.0's migrations and `dispatch` stubbed.

| id | risk | status | test |
| --- | --- | --- | --- |
| UIRA-010 | security | confirmed | |
| UIRA-011 | security | confirmed | `test/root_actions/general_computation_test.rb` |
| UIRA-012 | other | confirmed | `test/root_actions/general_computation_test.rb` |
| UIRA-013 | host contract | confirmed | existing, not id-named: `test/root_actions/active_job_monitor_test.rb`; frame height: `test/assets/ui_js_test.rb` (source) and the host's `test/system/job_monitor_test.rb` (browser) |
| UIRA-014 | other | confirmed | |
| UIRA-015 | other | confirmed | |
| UIRA-016 | other | confirmed | |
| UIRA-017 | external integrations | confirmed | `test/root_actions/push_notification_test_test.rb` |
| UIRA-050 | security | confirmed | `test/root_actions/general_computation_test.rb`, `test/channels/general_computation_channel_test.rb` |

**UIRA-010 Root actions need the ability.** Given a signed-in user with no admin flag and no role
permission for the action, when they GET or POST `/app/general_computation` or
`/app/push_notification_test` (or GET `/app/active_job_monitor`), then they are redirected (`302`) to
the dashboard `/app/` and nothing runs. An admin (`can :manage, :all`, thecore_auth_commons) passes.

**UIRA-011 `general_computation` touches only UserPreference.** Given an admin, when a JSON request names
any model other than `UserPreference` (e.g. `model: "User"`, `finders: {email: "ann@example.com"}`,
`fields: {admin: false, locale: "it"}`), then the answer is `403 {"message":"Forbidden"}` and nothing
is read or written. Fixed in 3.11.0 ([#26](https://github.com/gabrieletassoni/thecore_ui_rails_admin/issues/26)): before it, the model was
`params[:model].camelize.constantize` and the attributes passed `params.permit!`, so that request turned
off the admin's own admin flag and answered `200`.

**UIRA-012 Unknown verbs and HTML requests.** Given an admin, when a JSON request carries a `verb`
other than `upsert` or `load`, then the answer is `400 {"message":"Unknown verb"}` and nothing is read
or written; PUT, PATCH and DELETE are not routed (`404`); a non-JSON GET renders the empty "General
Computation" page (`200`). Fixed in 3.11.0 ([#26](https://github.com/gabrieletassoni/thecore_ui_rails_admin/issues/26)): before it, an unknown verb answered
`200 {"message":"No message"}` and the action accepted GET, POST, PUT, PATCH and DELETE.

**UIRA-013 The jobs monitor embeds the background-jobs dashboard.** Given thecore_background_jobs with
`monitor_path`, when an admin opens `/app/active_job_monitor`, then the page embeds an iframe whose `src`
is `ThecoreBackgroundJobs.monitor_path`; without `monitor_path` (thecore_background_jobs < 3.1) it is
`"#{RAILS_RELATIVE_URL_ROOT or "/"}/jobs"` with duplicate slashes squeezed. The action is labelled
`Jobs` in English and Italian, in the menu, title and breadcrumb. The iframe does not scroll: its height
follows the framed page, also after a tab change inside it (Mission Control changes tab through Turbo Drive,
with no iframe load event). Fixed in 3.13.1: before it, the height was taken once on load, and a longer tab
was cut off below its tabs.

**UIRA-014 The push page lists subscribers only after a search.** Given active subscribers for
`bob@example.com` and `carol@x.org` and an expired one for `bob@example.com`, when an admin opens
`/app/push_notification_test` with no `q`, then the badge reads `2 active subscriber(s)`, the email
suggestions are `bob@example.com` and `carol@x.org`, and no subscriber checkbox is shown (the
no-filter disclaimer instead).

**UIRA-015 The search is a case-insensitive email substring over active subscribers.** Given the
subscribers above, when `q` is `BOB`, then only the active subscriber of `bob@example.com` is listed;
`q=%` lists both active ones; a `q` matching nobody shows `No active subscribers found for this email.`

**UIRA-016 A blank title sends nothing.** Given an admin, when they POST a `title` that is empty or
only spaces, then the page re-renders with `422` and `Title can't be blank`, and no message is stored
or dispatched.

**UIRA-017 Sending creates one message per selected active subscriber.** Given an admin, an active
subscriber 1 and an expired subscriber 3, when they POST `title: " Hi "`, `body: "b"`, `url: ""` and
`subscriber_ids: [1, 3, 0, -1, "x", 999]`, then one `PushMessage` (`title` `"Hi"`, `body` `"b"`, `url`
and `icon` nil) is stored and dispatched through `ThecoreBackendCommons::PushNotificationService.dispatch`
for subscriber 1 only: ids of expired subscribers, ids that are not positive integers and ids not
found are ignored. The answer redirects to `/app/push_notification_test` with `Sent test notification
to 1 subscriber(s)`; with no id it says `0 subscriber(s)`. Fixed in 3.11.0
([#28](https://github.com/gabrieletassoni/thecore_ui_rails_admin/issues/28)): before it, an expired
subscriber whose id was posted was sent to and counted (`2 subscriber(s)`).

**UIRA-050 `general_computation` results reach only the requesting user.** Given ann and bob signed
in over Action Cable, when ann runs an `upsert` or a `load`, then `{topic: "general_computation",
status:, message:}` (the `load` message is ann's row) is broadcast only on ann's
`GeneralComputationChannel` stream (`app/channels/general_computation_channel.rb`, `stream_for
current_user`); bob's stream and the shared `messages` room get nothing. A subscription to
`GeneralComputationChannel` streams only the connected user's results. Fixed in 3.11.0
([#39](https://github.com/gabrieletassoni/thecore_ui_rails_admin/issues/39)): before it,
every result went to the `messages` room, which every signed-in client of any frontend hears.

## SavedFilter model

A RailsAdmin list filter saved under a name: `app/models/saved_filter.rb`, table from
`db/migrate/20250429155934_create_saved_filters.rb` and
`20250430081805_rename_model_name_to_abstract_model_name_in_saved_filter.rb` (`model_name` became
`abstract_model_name`; the rename rescues `ActiveRecord::StatementInvalid` and only prints
`Error: ...`, internal). `ThecoreUiRailsAdminUserConcern` gives `User` `has_many :saved_filters,
foreign_key: :admin_user_id, dependent: :destroy` and hides it in the User form. The only callers are
this gem's `save_filters` and `load_filters` collection actions (Collection actions seam); outside
this ATOM only thecore_generators' collection-action generator mentions the name, in a template
(searched: MyTask IMAS and its bundle, `vendor/hosts/*`, `vendor/atoms/*`, `vendor/submodules/*`).
No guard. Probed 2026-12-12 in the Dummy app on PostgreSQL (its `saved_filters` table mirrors the
migrations, `test/support/rails_admin_request_tables.rb`).

| id | risk | status | test |
| --- | --- | --- | --- |
| UIRA-018 | data integrity | confirmed | `test/saved_filter_test.rb` |
| UIRA-019 | security | confirmed | `test/collection_actions/save_filters_test.rb`, `test/saved_filter_test.rb` |
| UIRA-020 | other | confirmed | |

**UIRA-018 A saved filter needs a model, a name and a query.** Given a `SavedFilter` with no
`abstract_model_name`, when it is validated, then it is invalid with `Abstract model name can't be
blank`; with no `name` and no `query_string` it is invalid with `Name can't be blank` and `Query
string can't be blank`; two filters may share a name. Fixed in 3.11.0
([#29](https://github.com/gabrieletassoni/thecore_ui_rails_admin/issues/29)): before it, the
validation named `model_name` (ActiveRecord's always-present `ActiveModel::Name`, since the column
rename), so a filter without `abstract_model_name` was valid.

**UIRA-019 Saved filters belong to their user.** Given admin ann, when ann saves `Admins` through
`save_filters`, then the filter's owner (`admin_user_id`) is ann. When a user is destroyed, their
filters are destroyed with them (`dependent: :destroy`) and the ownerless ones stay. Which filters a
user sees and deletes is UIRA-053 and UIRA-054. Fixed in 3.11.0
([#30](https://github.com/gabrieletassoni/thecore_ui_rails_admin/issues/30)): before it, filters were
saved without an owner.

**UIRA-020 Hidden from the RailsAdmin menu.** Given the RailsAdmin config, then `SavedFilter` is not
listed (`visible false`), and the User form does not show the `saved_filters` field.

## Collection actions

The two RailsAdmin collection actions on every model list: `save_filters`
(`lib/collection_actions/save_filters.rb`, GET/POST, view `save_filters.html.erb`, preview built by
`RailsAdminFilterControllerHelper.filters_html_list`, `lib/rails_admin_filter_controller_helper.rb`)
and `load_filters` (`lib/collection_actions/load_filters.rb`, GET/DELETE, view
`load_filters.html.erb`). Both are shown when `authorized?`; a user without the ability is
redirected like any root action (UIRA-010; probe: a non-admin got `302` on `load_filters`). No caller
outside this ATOM (see SavedFilter model). Which filters are listed and deletable is UIRA-053 and UIRA-054
(each user's own plus the shared ones), always within the current model (UIRA-025, UIRA-026). The
delete link is `data-method="delete"`: RailsAdmin 3.3's layout loads and starts rails-ujs (Sprockets
`require 'rails-ujs'`; importmap/webpack `Rails.start()`), whose DELETE Turbo then submits (read from
the gem sources; the tests render the inner content layout).

| id | risk | status | test |
| --- | --- | --- | --- |
| UIRA-021 | other | confirmed | existing, not id-named: `test/collection_actions/save_filters_test.rb` |
| UIRA-022 | other | confirmed | `test/collection_actions/save_filters_test.rb` |
| UIRA-023 | security | confirmed | `test/collection_actions/save_filters_test.rb` |
| UIRA-024 | data integrity | confirmed | existing, not id-named: `test/collection_actions/save_filters_test.rb` |
| UIRA-025 | other | confirmed | `test/collection_actions/load_filters_model_test.rb` |
| UIRA-026 | data integrity | confirmed | `test/collection_actions/load_filters_model_test.rb` |
| UIRA-053 | security | confirmed | `test/collection_actions/load_filters_test.rb` |
| UIRA-054 | security | confirmed | `test/collection_actions/load_filters_test.rb` |
| UIRA-058 | security | confirmed | `test/collection_actions/import_ldap_users_test.rb` |
| UIRA-059 | data integrity | confirmed | `test/member_actions/delete_notice_test.rb` |

**UIRA-021 Nothing to save goes back to the list.** Given a signed-in admin, when they open or POST
`/app/user/save_filters` with no Referer, a malformed one, or a Referer without a query string, then
they are redirected to the list with `There are no filters to save: apply some filters to the list
first.` and nothing is stored.

**UIRA-022 The form previews the filters in words.** Given the Referer
`/app/user?f[email][1][o]=like&f[email][1][v]=admin&sort=email&page=2`, when the admin opens
`save_filters`, then the page shows a required `Filter Name` field and the preview `Email Like admin`.
The preview joins one `<label> <operator> <value>` line per condition with `<br>`: `true` and `false`
read `Yes` and `No`, array values are joined with `, `, conditions with a blank operator or value are
skipped; no `f` parameter reads `No filters to be saved`, an unknown model `Unknown model`.

**UIRA-023 The preview shows the Referer's values as text.** Given a Referer whose filter value, field
name or operator contains HTML (`<img src=x onerror=alert(1)>`), when the admin opens `save_filters`,
then the preview shows it escaped (`Email Is &lt;img src=x onerror=alert(1)&gt;`) and the page holds no
such tag; only the `<br>` between conditions is markup. Fixed in 3.11.0
([#31](https://github.com/gabrieletassoni/thecore_ui_rails_admin/issues/31)): before it, the preview was
built unescaped and marked `html_safe`, so any page linking to `/app/<model>/save_filters` could run
script in the admin's page (reflected XSS).

**UIRA-024 Saving stores the whole list query.** Given the Referer above, when the admin POSTs
`filter_name: "Admins"`, then a `SavedFilter` is stored with `abstract_model_name` `"User"`, `name`
`"Admins"`, `query_string` the Referer's full query (`sort` and `page` included) and the admin as
owner (UIRA-019), and the admin is redirected to `/app/user` with `Filter saved!`. A blank
`filter_name` stores nothing and goes back to the Referer with `Validation Error: Name can't be
blank`; the same name again stores a second filter.

**UIRA-025 The load page links the model's saved filters.** Given admin ann's `Mine` and the shared
`Shared` on `user` (query `f[admin][1][v]=true`, UIRA-053), when ann opens `/app/user/load_filters`,
then each is listed by name with a link to `/app/user?f[admin][1][v]=true` and a delete link
`/app/user/load_filters?id_to_delete=<id>` (only where ann may delete it, UIRA-054). A namespaced
model works the same: ann's `Main` saved on `thecore_settings~setting` (stored as
`ThecoreSettings::Setting`) is listed on `/app/thecore_settings~setting/load_filters` and links to
`/app/thecore_settings~setting?f[admin][1][v]=true`. Fixed in 3.11.0
([#32](https://github.com/gabrieletassoni/thecore_ui_rails_admin/issues/32)): before it, a namespaced
model's list was always empty (lookup by `params[:model_name].classify`) and its link would have
pointed at `thecore_settings/setting`.

**UIRA-026 Only a DELETE deletes, and only within the current model.** Given a filter the user may
delete (UIRA-054), when `load_filters` gets `DELETE ...?id_to_delete=<id>` on that filter's model,
then the filter is destroyed and the answer is `303` to that model's load page, which shows `Filter
deleted!` and the remaining filters. A GET with `id_to_delete` deletes nothing and just lists; a
DELETE of a filter of another model (`Role`'s from `/app/user/load_filters`) answers `404` and deletes
nothing. Fixed in 3.11.0 ([#32](https://github.com/gabrieletassoni/thecore_ui_rails_admin/issues/32)):
before it, any request with `id_to_delete`, a plain GET included, destroyed that filter whatever its
model, and the DELETE answered `200`, which Turbo refuses after a form submission.

**UIRA-053 The load page lists the user's own filters and the shared ones.** Given admin ann's
`Mine`, bob's `Bob's` and an ownerless `Shared` (saved before owners existed, UIRA-019), all on
`user`, when ann opens `/app/user/load_filters`, then `Mine` and `Shared` are listed, never `Bob's`.
Fixed in 3.11.0 ([#30](https://github.com/gabrieletassoni/thecore_ui_rails_admin/issues/30)):
before it, every user who may open `load_filters` saw every filter of the model.

**UIRA-054 A user deletes only their own filters, an admin also the shared ones.** Given the filters
above and bob, a user who is not an admin but whose role grants the filter actions, when
`load_filters` gets `DELETE ...?id_to_delete=<id>`, then bob deletes `Bob's` (redirected to the load page:
`Filter deleted!`, `Shared` listed, UIRA-026) and ann deletes `Shared`; any other id, `Bob's` for ann, `Shared` for bob or an
unknown id, answers `404` and deletes nothing. The delete link shows only on the filters the user may
delete: ann sees it on `Mine` and `Shared`, bob only on `Bob's`. Fixed in 3.11.0
([#30](https://github.com/gabrieletassoni/thecore_ui_rails_admin/issues/30)): before it, any user who
may open `load_filters` deleted any filter.

**UIRA-058 Import LDAP users now.** Given the LDAP servers list, when a user with the ability opens
`import_ldap_users`, then a page says what the import does with an `Import now` button; its POST
enqueues thecore_auth_commons' `BackgroundLdapImportJob` and answers `303` to the list with
`LDAP import queued: follow it in Jobs`; on any other model the action answers `404`; a user without
the ability is refused like every action (UIRA-036) and nothing is enqueued. New in 3.12.0
([#42](https://github.com/gabrieletassoni/thecore_ui_rails_admin/issues/42), pair of thecore_auth_commons AUTH-081).

**UIRA-059 The delete page tells what happens to each related item.** Given a record with children,
when an admin opens its delete page (and the bulk delete page, which renders the same notice), then the
children are grouped by their association's `dependent`: `:destroy`/`:delete*` under "Deleted with it",
`:restrict_with_*` under a warning that they block the deletion (assign them elsewhere or delete them
first), `:nullify` under "Kept, no longer linked"; children of associations with no `dependent` and of
`through` associations are not listed. Confirming the delete of a record with a restricted child
re-renders the page (406) with the model's error, and nothing is deleted. The page heading reads "…? What
happens to its related items:" (it: "Cosa succede ai suoi elementi collegati:"). Fixed in 3.14.0
([#47](https://github.com/gabrieletassoni/thecore_ui_rails_admin/issues/47)): before it, RailsAdmin listed every child under "may be
deleted or orphaned", so a print template's printer looked like it would be deleted with it (MyDeli
test on Labs, 2026-12-14).

## Member actions

The RailsAdmin member actions this gem ships in `lib/member_actions/`: `change_password` (GET/PATCH,
shown on `User` rows, view `change_password.html.erb`) and `test_ldap_server` (GET/POST, shown on
`LdapServer` rows, views `test_ldap_server.html.erb` and `.js.erb`), both required from
`config/initializers/after_initialize.rb`. The unregistered `import_users_from_ldap` action (its
`require` was commented out as "a bit risky to have it in the UI") was removed after 3.10.1 with its
view, assets and locale keys; it never had an inventory entry
([#35](https://github.com/gabrieletassoni/thecore_ui_rails_admin/issues/35); `BackgroundLdapImportJob`
stays in thecore_auth_commons). Authorization is RailsAdmin's per action and object (admins pass, UIRA-010).
`LdapServer#test_connection` and `Ldap::Authenticator#auth_on_single_server` come from
thecore_auth_commons (in the closure, >= 3.6.5). No caller outside this ATOM. Probed 2026-12-12 in the
Dummy app on PostgreSQL (password length 6..128 there; the host's Devise config decides it).

| id | risk | status | test |
| --- | --- | --- | --- |
| UIRA-027 | security | confirmed | existing, not id-named: `test/member_actions/change_password_test.rb` |
| UIRA-028 | security | confirmed | existing, not id-named: `test/member_actions/change_password_test.rb` |
| UIRA-029 | other | confirmed | `test/member_actions/change_password_test.rb` |
| UIRA-055 | other | confirmed | `test/member_actions/change_password_test.rb` |
| UIRA-030 | external integrations | confirmed | existing, not id-named: `test/member_actions/test_ldap_server_test.rb` |
| UIRA-031 | external integrations | confirmed | `test/member_actions/test_ldap_server_test.rb` |

**UIRA-027 Only an authorized user changes a password.** Given a signed-in admin, when they PATCH
`/app/user/<id>/change_password` with `user[password]` and `user[password_confirmation]` both
`N3w$ecretX` for another user, then that user's password is changed and the admin is redirected to
`/app/user` with `Your password was changed successfully`. A non-admin with no role permission is
redirected to `/app/` (`302`) on GET and PATCH, even for their own row, and nothing changes. The action
is offered only on `User` rows.

**UIRA-028 A refused password re-renders the form.** Given the change_password form, when the
password is too short (`short`) or the confirmation does not match, then the answer is `406` with the
form again, each field's own error inline (`is too short (minimum is 6 characters)` in the Dummy app),
a generic error banner that does not repeat it, the password fields empty, and the password unchanged.
The page shows the requirements with the configured minimum length (`User.password_length.min`).

**UIRA-029 Changing your own password keeps you signed in.** Given a signed-in admin, when they PATCH
their own `/app/user/<id>/change_password` with `user[password]` and `user[password_confirmation]`
both `Own$ecret9X`, then the answer redirects to `/app/user`, the next GET of a RailsAdmin page
answers `200` (still signed in) and the new password is stored. When they change another user's password
(`Bob$ecret9X`), the session stays theirs: the next request's current user is the admin, not the
other user. Fixed in 3.11.0 ([#33](https://github.com/gabrieletassoni/thecore_ui_rails_admin/issues/33)):
before it, Devise's session rotation signed the admin out after changing their own password (the next
request went to `/users/sign_in`).

**UIRA-055 A malformed password change re-renders the form.** Given the change_password form, when a
PATCH has no `user` parameter, a `user` that is not an object (`"foo"`), no `user[password]`, or
passwords that are not text (`user[password][]=Abcdefgh1$`), then the answer is `406` with the form,
its two password fields and the banner `Warning! Please correct the highlighted field(s) below.`, and
the password is unchanged. Fixed in 3.11.0
([#33](https://github.com/gabrieletassoni/thecore_ui_rails_admin/issues/33)): before it, no `user` or
a `user` string answered `500`, and no `user[password]` redirected with the success banner while
changing nothing.

**UIRA-030 The server test reports the admin bind.** Given an `LdapServer`, when an admin opens
`/app/ldap_server/<id>/test_ldap_server`, then the page shows success only if the admin bind worked,
otherwise danger with the reason (no admin credentials, connection refused, wrong password); never a
`500`. The page lists host, port, admin DN, base DN, SSL and authentication field, never the admin
password.

**UIRA-031 A user's credentials are tested only on a working server.** Given a server whose test
succeeded, when an admin POSTs `email` and `password` by XHR, then the answer adds whether that user
authenticated (`warning` if not) and, if so, shows the user's DN and attributes exactly as LDAP returns
them, as text (a DN `cn=O'Brien & <Co>,dc=example,dc=com` reads so; a value `<img src=x onerror=alert(1)>`
shows literally; invalid UTF-8 in the DN or a value replaced by `�`, never a `500`); a server whose
test failed never tries the user; an LDAP or connection error while authenticating is shown as danger
with its message, no `500` and no user. Fixed in 3.11.0 ([#34](https://github.com/gabrieletassoni/thecore_ui_rails_admin/issues/34)):
before it, the DN was shown with literal HTML entities (`cn=O&#39;Brien`) and a DN that was not
valid UTF-8 answered `500`.

## Abilities

`Abilities::ThecoreUiRailsAdmin` (`config/initializers/abilities.rb`) and
`FinalAbilities::ThecoreUiRailsAdmin` (`config/initializers/final_abilities.rb`), merged by
thecore_auth_commons' `ThecoreAuthCommonsCanCanCanConcern#initialize` (>= 3.15.0):
`Abilities::ThecoreAuthCommons` first (admins get `can :manage, :all`, minus `create Action` and
destroying themselves), then every other `Abilities::*` class in `Abilities.constants(false)` order (in
the Dummy app: ThecoreBackgroundJobs, ThecoreUiRailsAdmin, ThecoreUiCommons, ThecoreBackendCommons),
then the user's database role `Permission`s, in id order, then every `FinalAbilities::*` class in name
order; CanCanCan rules are "last wins". No guard; `ThecoreSettings::Setting` and `Action` are in the
closure. Probed 2026-12-12 with `Ability.new(user)` in the Dummy app.

| id | risk | status | test |
| --- | --- | --- | --- |
| UIRA-032 | security | confirmed | |
| UIRA-033 | security | confirmed | `test/abilities_test.rb` |
| UIRA-060 | security | confirmed | `test/abilities_test.rb` |

**UIRA-032 Everyone signed in reaches RailsAdmin and its dashboard.** Given any user, admin or not
(even `nil`), when the ability is built, then `can?(:access, :rails_admin)` and
`can?(:read, :dashboard)` are true; a non-admin with no role permission can do nothing else (no
`index` on `User`, `ThecoreSettings::Setting` or `Action`).

**UIRA-033 Settings and Actions are list-and-edit only, whatever the roles say.** Given an admin, or
a non-admin whose role has the permission `can manage all`, when the ability is built, then on
`ThecoreSettings::Setting` `index` and `edit` are allowed and `create`, `destroy` and `show` are not;
on `Action` `index` is allowed and `edit`, `update`, `show`, `destroy` and `create` are not; the role
user keeps the rest (`access` RailsAdmin, `destroy` a `User`). Fixed in 3.11.0
([#36](https://github.com/gabrieletassoni/thecore_ui_rails_admin/issues/36), with thecore_auth_commons
3.15.0's `FinalAbilities`): before it, the role permissions were applied after these rules, so
`can manage all` re-allowed them (and `create Action` was refused to admins only).

**UIRA-060 Self-editable User attributes stay on the API.** Given thecore_auth_commons' self-editable
User attributes registered (AUTH-098) and a non-admin, then `cannot :edit` their own User
(`FinalAbilities::ThecoreUiRailsAdmin`): RailsAdmin's edit form, which does not check attributes and
would save every field, refuses it, while `can :update` of the registered attributes (the API,
model_driven_api MDA-141) and `change_password` stay; an admin edits every record. Nothing registered:
no change. New in 3.14.0 (thecore_auth_commons#57).

## Export and bulk delete concerns

`ExportConcern` and `BulkDeleteConcern` (`config/initializers/concern_export.rb`,
`concern_bulk_delete.rb`), included into RailsAdmin's `Export` and `BulkDelete` actions by
`after_initialize.rb`. Each prints `Export Concern from ThecoreUiRailsAdmin` /
`BulkDelete Concern from ThecoreUiRailsAdmin` to stdout when loaded (internal). The export screen's
default-fields buttons are UserPreference entries (UIRA-008, UIRA-009). Read from the code only: in the
Dummy app a model list page fails on missing tables (thecore_backend_commons' hooks) and redirects.

| id | risk | status | test |
| --- | --- | --- | --- |
| UIRA-034 | other | confirmed | |

**UIRA-034 Export and bulk delete appear only on a non-empty list.** Given a model list
(`index`), when it renders, then the Export and bulk Delete buttons are shown only if the user is
authorized for them and the current page has records; on any other page they keep RailsAdmin's own
visibility. Export also works on the selected rows (`bulkable? true`).

## Wiring hub

`config/initializers/after_initialize.rb`, in two hooks. In `config.to_prepare` (at boot and after
every code reload in development, since 3.14.1, UIRA-062): sets `RailsAdminAbstractController`
(`lib/rails_admin_abstract_controller.rb`: locale from `current_user.locale`, database and validation
errors turned into a flash and a redirect back) as RailsAdmin's parent controller; includes
`ConcernRAApplicationController` (`config/initializers/concern_r_a_application_controller.rb`, the
private `after_sign_in_path_for`) into the host's `ApplicationController` and RailsAdmin's; rescues
`CanCan::AccessDenied`; includes the per-model concerns (their seams). In `config.after_initialize`
(prints `ThecoreUiRailsAdmin after_initialize`), through `ThecoreUiRailsAdmin.apply_base_rails_admin_config`
(`lib/thecore_ui_rails_admin/rails_admin_config.rb`): authenticates with Warden scope `:user` and
authorizes with CanCanCan; sets the app name, no gravatar, `display_name` first among label methods, and
the excluded models; includes the Export/BulkDelete concerns; after a development code reload the
`to_prepare` block applies all of it again, with every ATOM's action files and the blocks given to
`configure_rails_admin` (UIRA-063, UIRA-064); calls
`RailsAdmin::Config::Actions.all` before requiring this gem's actions. Host contract (ADR 0014 kind C,
see Optional integrations): `ApplicationController`, `User` (with `locale`), `Ability`. Probed
2026-12-12 in the Dummy app on PostgreSQL, signing in through Devise's `/users/sign_in`.

| id | risk | status | test |
| --- | --- | --- | --- |
| UIRA-035 | security | confirmed | |
| UIRA-036 | security | confirmed | existing, not id-named: `test/access_denied_test.rb` |
| UIRA-037 | security | confirmed | existing, not id-named: `test/csrf_test.rb` |
| UIRA-038 | host contract | confirmed | `test/sign_in_landing_test.rb` |
| UIRA-061 | security | confirmed | `test/ra_application_controller_test.rb` |
| UIRA-062 | other | confirmed | `test/ra_application_controller_test.rb` |
| UIRA-063 | security | confirmed | `test/rails_admin_reload_test.rb` |
| UIRA-064 | host contract | confirmed | `test/rails_admin_reload_test.rb` |
| UIRA-039 | host contract | confirmed | `test/main_app_name_test.rb` |
| UIRA-040 | other | confirmed | existing, not id-named: `test/solid_models_hidden_test.rb`, `test/used_token_hidden_test.rb` |
| UIRA-056 | security | confirmed | `test/otp_challenge_hidden_test.rb` |

**UIRA-035 Every RailsAdmin page needs a signed-in user.** Given no session, when any RailsAdmin page
is requested (`/app/`, `/app/user`), then the answer redirects (`302`) to `/users/sign_in` and the page
is remembered for after sign-in.

**UIRA-036 A forbidden action goes back with the denial message.** Given a signed-in user without the
ability, when they open a forbidden action from a page, then they are redirected back to that page,
or to the dashboard when there is no Referer, with `You are not authorized to access this page.`

**UIRA-037 Writes need the CSRF token.** Given a signed-in admin, when a RailsAdmin POST arrives
without the authenticity token, then it is refused with `422`.

**UIRA-038 Where a user lands after signing in.** Given a user signing in, then the locale becomes the
user's `locale` (or the default), and they are redirected to the page they asked for before signing in
(a role user who opened `/app/user` lands on `/app/user`); when there is none, to the root action named
by the setting `main.after_sign_in_redirect_to_root_action` if they can read it (probe:
`active_job_monitor` → `/app/active_job_monitor`), otherwise to the first root action they can read (the
dashboard, `/app/`). With no readable root action they are signed out and sent to `/` with `Your user is
not authorized to access any page.` A doubled `RAILS_RELATIVE_URL_ROOT` prefix is collapsed. RailsAdmin
still denies the asked page to a user who may not open it (UIRA-036). Fixed in 3.11.0
([#37](https://github.com/gabrieletassoni/thecore_ui_rails_admin/issues/37)): before it, the asked-for
page was used only for users with `manage all` (`can?(resource, :all)`, arguments swapped), so a role
user always landed on the dashboard.

**UIRA-061 The sign-in redirect is not an action.** Given a host controller inheriting
`ApplicationController`, `InfoController` or `RailsAdmin::MainController`, then `after_sign_in_path_for`
is not among its `action_methods` (it is private; Devise calls it with an implicit receiver, so UIRA-038
is unchanged). Fixed in 3.14.1 ([#45](https://github.com/gabrieletassoni/thecore_ui_rails_admin/issues/45),
pair of thecore_ui_commons UIC-029): before it, it was a public method reachable as an action by any
wildcard route.

**UIRA-062 The includes survive a code reload.** Given development with reloading, when
`Rails.application.reloader.reload!`, then `ApplicationController` and `RailsAdmin::ApplicationController`
include `ConcernRAApplicationController` again, and `Role`, `User`, `RoleUser`, `PushSubscriber`,
`PushMessage`, `Action`, `PermissionRole`, `Permission`, `Predicate`, `Target`, `ThecoreSettings::Setting`
and `LdapServer` include their RailsAdmin concerns again (`config.to_prepare`), and RailsAdmin, which
resets its configuration at a reload, has each model's configuration again (`RailsAdmin::Config.registry`).
`ThecoreSettings::Setting` is not reloaded (thecore_settings requires it), so its include is a no-op:
`to_prepare` calls `ThecoreUiRailsAdminSettingsConcern.configure_rails_admin` instead, which keeps the
Secret masking (SET-007/SET-008) after a reload. The Dummy app's `User` is preloaded, so not reloaded and
left out of the configuration check; in a host it is thecore_auth_commons' reloadable model. Fixed in 3.14.1
([#43](https://github.com/gabrieletassoni/thecore_ui_rails_admin/issues/43),
[#46](https://github.com/gabrieletassoni/thecore_ui_rails_admin/issues/46), pair of thecore_ui_commons
UIC-031): before it, a reload dropped them until the server restarted, so after signing in a user landed
on Devise's default (the sign-in page) and the auth models lost their RailsAdmin configuration.

**UIRA-063 RailsAdmin's configuration survives a code reload.** Given development with reloading, when
`Rails.application.reloader.reload!` (RailsAdmin resets its configuration and loads only the host's
`config/initializers/rails_admin.rb`), then `authenticate_with` and `authorize_with :cancancan` are set
again, as are `current_user_method`, the app name, no gravatar, the label methods and the excluded models
(`UsedToken`, `OtpChallenge`, Solid Queue), and the root, member and collection actions are the same list
in the same order as before the reload: this gem's and every other ATOM's (any file already required under
`lib/root_actions`, `lib/member_actions`, `lib/collection_actions` is `load`ed again; the Dummy app's
`other_atom_probe` stands in for another ATOM). Fixed in 3.15.0
([#48](https://github.com/gabrieletassoni/thecore_ui_rails_admin/issues/48)): before it, after a reload
RailsAdmin in development ran without CanCanCan authorization and without the custom actions until the
server restarted.

**UIRA-064 The configure_rails_admin hook.** Given a block given to
`ThecoreUiRailsAdmin.configure_rails_admin { |config| ... }` (another ATOM's RailsAdmin configuration that
is not an action file, e.g. thecore-spot-overrides' `label_methods`), then it runs with
`RailsAdmin::Config` at once and again after every development code reload, after this gem's base
configuration; without reloading (test, production) it runs once, and so does the boot configuration.
It is called from an ATOM's `after_initialize`; a block given again from the same place (same source
location, e.g. a loop or code that runs again) replaces the earlier one, so after a reload it runs once
(3.15.1). Added in 3.15.0 ([#48](https://github.com/gabrieletassoni/thecore_ui_rails_admin/issues/48)).

**UIRA-039 The app name shown in RailsAdmin.** Given the setting `main.app_name` with `raw` `SetApp`,
then RailsAdmin's main app name is `SetApp`; without it, `ENV["APP_NAME"]` (`EnvApp`); without both,
or with both blank, `Thecore`. A setting that cannot be read (e.g. no table yet) counts as missing.
Fixed in 3.11.0 ([#37](https://github.com/gabrieletassoni/thecore_ui_rails_admin/issues/37)): before
it, without both the name was `nil` (blank), and an unreadable setting gave `Thecore` even with
`APP_NAME` set.

**UIRA-040 RailsAdmin hides framework models.** Given the RailsAdmin config, then `ActionText::RichText`,
`ActionText::EncryptedRichText`, `ActiveStorage::Blob`, `ActiveStorage::Attachment`,
`ActiveStorage::VariantRecord`, `ActionMailbox::InboundEmail`, `UsedToken` and every Solid Queue and
Solid Cable model (when those gems are loaded) are excluded, the other models stay listed; gravatars
are off and `display_name` is the first label method (then `name`, `title`).

**UIRA-056 RailsAdmin hides the OTP challenges.** Given the RailsAdmin config, then `OtpChallenge`
(thecore_auth_commons' email one-time codes) is excluded by name and not listed. New in 3.12.0
([#40](https://github.com/gabrieletassoni/thecore_ui_rails_admin/issues/40)): the maintainer's rule, technical tables nobody administers stay out of the menu.

## Per-model RailsAdmin concerns and default navigation

The RailsAdmin configuration this gem injects onto models defined elsewhere, from the
`config.to_prepare` block of `after_initialize.rb` (UIRA-062): `ThecoreUiRailsAdmin<Model>Concern` in
`config/initializers/concern_*.rb` for `User`, `Role`, `RoleUser`, `Permission`, `PermissionRole`,
`Predicate`, `Target`, `Action` (thecore_auth_commons / thecore_backend_commons), `PushSubscriber`,
`PushMessage` (thecore_backend_commons), `LdapServer` and `ThecoreSettings::Setting` (Settings RailsAdmin
config seam); and
`ThecoreUiRailsAdminDefaultNavigationConcern` (`concern_default_navigation.rb`), registered in
`ThecoreBackendCommons::DefaultModuleRegistry` so every model gets it (`docs/agents/default-navigation.md`).
The User concern's associations and `locale_enum` (`Italiano`/`it`, `English`/`en`) are described with
UIRA-005 and UIRA-019. Field lists are read from the code: the Dummy app's auth tables carry only their
ids, so a probe of the visible fields says nothing about a host. Each concern file prints
`<Model> Concern from ThecoreUiRailsAdmin` when loaded (internal).

| id | risk | status | test |
| --- | --- | --- | --- |
| UIRA-041 | host contract | confirmed | existing, not id-named: `test/thecore_ui_rails_admin_test.rb` |
| UIRA-042 | security | confirmed | `test/ldap_server_rails_admin_test.rb` (3.12.0 fields only) |
| UIRA-043 | other | confirmed | |
| UIRA-044 | security | confirmed | `test/push_tables_hidden_test.rb` |
| UIRA-057 | security | confirmed | `test/ldap_server_rails_admin_test.rb` |

**UIRA-041 Every model gets a default menu group and icon.** Given a model with no RailsAdmin concern
of its own, then it is listed under `Registries` (`admin.registries.label`) with the icon `fa fa-table`;
a model with its own concern keeps its explicit `navigation_label`, `navigation_icon` and field-level
config, which win over the default.

**UIRA-042 The User form never exposes credentials or tracking.** Given the User model in RailsAdmin,
then it is in the `Settings` group under `Role` with the icon `fa fa-user-circle`; `id`,
`remember_created_at`, `sign_in_count`, the current/last sign-in times and IPs, `lock_version`,
`role_users`, `saved_filters` and `user_preferences` are hidden; `auth_source` is read-only; since
3.12.0 the OAuth identity `oauth_provider` and `oauth_uid` are hidden and `admin_granted_by_ldap`,
`locked_by_ldap` read-only (thecore_auth_commons 3.16.0's columns). On create,
`password` and `password_confirmation` are required, the password help reads `Required. Length of
<min>-<max>.` from `User.password_length`; on edit both are hidden (passwords change only through
UIRA-027).

**UIRA-043 Authorization models live in Settings, mostly hidden.** Given RailsAdmin, then `Role` is
listed in `Settings` (icon `fas fa-users`) with fields `name` and `permissions` (the list adds
`created_at`, `updated_at`; show has no `id`); `RoleUser`, `Permission`, `PermissionRole`, `Predicate`,
`Target` and `Action` are in `Settings` but hidden from the menu, and `Permission`, `Predicate`,
`Target`, `Action` hide `id`, `lock_version`, `updated_at` (`Permission` also `permission_roles` and
`roles`).

**UIRA-044 Push tables stay out of the menu.** Given RailsAdmin, then `PushSubscriber` and
`PushMessage` are not in the menu (`visible false`), like the Solid tables; if reached by URL,
`PushSubscriber` (under `Push Notifications`, icon `fa fa-bell`) hides `p256dh`, `auth`, `created_at`
and `updated_at`, and `PushMessage` (under `PushSubscriber`, icon `fa fa-envelope`) its timestamps. The
push test root action (UIRA-017) keeps working. Changed in 3.13.0
([#44](https://github.com/gabrieletassoni/thecore_ui_rails_admin/issues/44), the maintainer's rule on
technical tables): before it both were listed.

**UIRA-057 LdapServer in RailsAdmin.** Given RailsAdmin, then `LdapServer` is listed in `Settings` with
the icon `fa fa-passport`; `admin_password` is a password field (empty in the edit form, a blank
submit keeps the stored value); `transport` is a choice of thecore_auth_commons' transports with their
translated labels (`plain` → `LDAP in clear (e.g. 389)` / `LDAP in chiaro (es. 389)`, …);
`ca_certificate` is a text area; `use_ssl` is hidden. New in 3.12.0 ([#41](https://github.com/gabrieletassoni/thecore_ui_rails_admin/issues/41)): moved from
thecore_auth_commons' `RailsAdmin::LdapServer` (its #45, ADR 0014 kind A) and requires
thecore_auth_commons >= 3.16.0.

## Layouts and assets

The RailsAdmin layout and views this gem overrides, and its front-end assets:
`app/views/layouts/rails_admin/application.html.erb` and `_controller_assets.html.erb`,
`app/views/rails_admin/main/dashboard.html.erb`, `_dashboard_block.html.erb`, `_form_boolean.html.erb`;
`app/assets/javascripts/rails_admin/custom/ui.js.erb` (with `thecore_ui_commons` and `channels/index`),
the `rails_admin/custom/*.scss` theme and `devise/custom/sessions.scss`, and the precompile list in
`config/initializers/assets.rb`. Read from the code only: the Dummy app has no asset pipeline and renders
the inner `rails_admin/content` layout (`docs/agents/test-infrastructure.md`). Every release/3 host uses
`asset_source :sprockets`. The export screen's default-fields script is UIRA-008/UIRA-009.

| id | risk | status | test |
| --- | --- | --- | --- |
| UIRA-045 | host contract | confirmed | |
| UIRA-046 | host contract | confirmed | |
| UIRA-047 | other | confirmed | |
| UIRA-048 | other | confirmed | `test/assets/ui_js_test.rb` |
| UIRA-049 | other | confirmed | |

**UIRA-045 The RailsAdmin layout.** Given any RailsAdmin page, then `<html lang>` is the current locale,
the head carries `<meta name="current-user-id" content="<current user id>">`, and the stylesheet and
script named `<controller>_<action>` are loaded for the asset source in use when they exist (a missing
one is skipped); an unknown `asset_source` raises `Unknown asset_source: <value>`.

**UIRA-046 The navbar shows the host's logo.** Given a host that provides `app_logo.svg` in its assets,
then every RailsAdmin page shows it before the brand name (`img.navbar-brand-logo`, alt
`Customer Logo`), once.

**UIRA-047 The dashboard shows one box per readable model.** Given the dashboard, then it shows a box
linking to each model list the user may `index`, labelled with the plural name and the model's
navigation icon (`file` when none), colours cycling `first`, `second`, `third`, `fourth`; when the
setting `models_in_dashboard` is not blank, only the models it names (comma-separated, spaces ignored).
The history block appears when an auditing adapter is configured and the user may see the history.

**UIRA-048 List page helpers.** Given a model list, then the "Export all" link asks
`I18n.t(:are_you_sure)` before following, and the Save filters link carries the list's current query
string; `ui.js.erb` itself calls the console only with `console.error` when saving the export
defaults fails (the files it requires, `thecore/ui` and `channels/index`, still log fixed strings).
Fixed in 3.11.0 ([#38](https://github.com/gabrieletassoni/thecore_ui_rails_admin/issues/38)):
before it, every page logged the current URL's parts (username and password included) to the console.

**UIRA-049 Boolean fields are button groups.** Given a boolean field in a RailsAdmin form, then it
renders as radio buttons styled as a button group: Yes (`btn-outline-success`) and No
(`btn-outline-danger`), plus an empty choice (`btn-outline-secondary`) when the column is nullable; the
current value is checked.

## Optional integrations

Every guard on a constant outside the gemspec's dependency closure, classified at the ATOM test
standard adoption (#23, 2026-12-10) per thecore ADR 0014. "No host loads it" was checked against
the release/3 host lockfiles (MyTask IMAS, mydeli-default/-luxottica, myiot-default,
myprint-default, mytask-default, mytrack-default, mywarehouse-bancolini/-default/-depetro/-imas).

| guard | seam | kind | action |
| --- | --- | --- | --- |
| thecore_settings' `Object.const_defined?('RailsAdmin')` and `base.respond_to?(:rails_admin)` (its `RailsAdminConfig`) | Settings RailsAdmin config | A | moved here from thecore_settings 3.5.0, with SET-007 and SET-008 and their tests; released as a pair: the gemspec requires thecore_settings >= 3.5.0, >= 3.7.0 since 3.10.1 (the edit partial lost the `html`, `code` and `simple_format_raw` editors with those kinds, thecore_settings#41) |
| `config/initializers/after_initialize.rb` `UsedToken rescue puts ...` (model_driven_api, not a dependency) | Wiring hub | D | the constant probe is deleted: `"UsedToken"` is excluded from RailsAdmin by name, which RailsAdmin accepts and which is harmless when model_driven_api is absent (`test/used_token_hidden_test.rb`) |
| `ApplicationController`, `User`, `Ability`, `ApplicationCable::Connection`, `ApplicationCable::Channel` (unguarded, used in `after_initialize.rb` and the engines it builds on) | Wiring hub | C | host contract: the host's classes; the Dummy app's `test/dummy/app/models` and `app/channels` stand in for them |

The UserPreference model, Root actions, SavedFilter model, Collection actions, Member actions, Abilities and Export and bulk delete concerns seams have no guard (`ThecoreBackendCommons.smart_merge` is in the closure).

Not integrations: `defined?(ThecoreBackgroundJobs)` in `ThecoreUiRailsAdmin.jobs_monitor_path`
(thecore_background_jobs is in the closure, via thecore_backend_commons; the `respond_to?(:monitor_path)`
fallback covers thecore_background_jobs < 3.1). `ThecoreSettings::Setting ... rescue "Thecore"` in
`main_app_name` (thecore_settings is in the closure; the rescue covers a missing table). The
`asset_source` branches of `layouts/rails_admin/_controller_assets.html.erb` mirror RailsAdmin's own
layout for the asset sources RailsAdmin supports (every release/3 host uses `:sprockets`).
`safe_constantize` / `constantize` in `rails_admin_filter_controller_helper.rb` and
`general_computation` resolve a model name given at runtime, not an optional gem.
