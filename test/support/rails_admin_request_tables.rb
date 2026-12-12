# Tables an authenticated request through the mounted rails_admin engine touches, created once per
# process by whichever request test requires this file first.

# `users` never had a backing table in the dummy app -- its User model
# existed only so other engines' `include`/route-drawing calls had
# something to find (see test/dummy/app/models/user.rb). Created here, the
# first place that actually needs to persist a User, so these tests can
# exercise real Devise validations end-to-end.
ActiveRecord::Base.connection.create_table(:users, force: true) do |t|
  t.string :email, default: ""
  t.string :encrypted_password, default: ""
  # `set_locale` (lib/rails_admin_abstract_controller.rb) does
  # `I18n.locale = current_user.locale` unconditionally for any signed-in
  # user -- a nil locale would raise I18n::InvalidLocale, so this needs a
  # real default, matching the production User's `locale` field.
  t.string :locale, default: "en"
  # `Abilities::ThecoreAuthCommons` grants `can :manage, :all` outright for
  # `user.admin?`: tests that create an admin need no Role/Permission graph, only
  # the empty join tables below (so `ThecoreAuthCommonsCanCanCanConcern#initialize`'s
  # unconditional `Permission.joins(roles: :users)` lookup has something to query).
  # A non-admin gets only the gem abilities (e.g. no :create on User).
  t.boolean :admin, default: false
  # thecore_auth_commons 3.16.0 bookkeeping (AUTH-070, AUTH-084, AUTH-096), configured by UIRA-042
  t.string :oauth_provider
  t.string :oauth_uid
  t.boolean :admin_granted_by_ldap, default: false, null: false
  t.boolean :locked_by_ldap, default: false, null: false
end

%i[permissions permission_roles roles role_users].each do |table_name|
  ActiveRecord::Base.connection.create_table(table_name, force: true) do |t|
    t.integer :permission_id if table_name == :permission_roles
    t.integer :role_id if %i[permission_roles role_users].include?(table_name)
    t.integer :user_id if table_name == :role_users
    t.string :name if table_name == :roles
    %i[predicate_id action_id target_id].each { |column| t.integer column } if table_name == :permissions
  end
end

# The vocabularies a role Permission names (`can` `manage` `all`), for the abilities tests.
%i[predicates actions targets].each do |table_name|
  ActiveRecord::Base.connection.create_table(table_name, force: true) { |t| t.string :name }
end

# `RailsAdmin::Config.main_app_name` (config/initializers/after_initialize.rb)
# queries `ThecoreSettings::Setting` on every rendered rails_admin layout. Its
# `rescue` covers a missing table, but on Postgres the failed statement still
# aborts the test's surrounding transaction, so every later query raises
# PG::InFailedSqlTransaction -- the table must exist (columns mirror
# thecore_settings' own CreateThecoreSettings migration).
ActiveRecord::Base.connection.create_table(:thecore_settings, force: true) do |t|
  t.boolean :enabled, default: true
  t.string :kind, null: false, default: "string"
  t.string :ns, default: "main"
  t.string :key, null: false
  t.text :raw
  t.string :label
  t.timestamps
end

# save_filters (lib/collection_actions/save_filters.rb) creates a SavedFilter; columns mirror
# db/migrate (CreateSavedFilters + the model_name -> abstract_model_name rename).
ActiveRecord::Base.connection.create_table(:saved_filters, force: true) do |t|
  t.string :abstract_model_name
  t.string :name
  t.text :query_string
  t.integer :admin_user_id
  t.timestamps
end

# test_ldap_server (lib/member_actions/test_ldap_server.rb) loads an LdapServer; columns mirror
# thecore_auth_commons' ldap_servers migrations.
ActiveRecord::Base.connection.create_table(:ldap_servers, force: true) do |t|
  t.string :host, null: false
  t.integer :port, default: 389
  t.string :base_dn, null: false
  t.string :admin_user
  t.string :admin_password
  t.integer :priority, default: 1
  t.boolean :use_ssl, default: false
  t.string :auth_field, default: "userPrincipalName"
  t.string :name
  t.string :surname
  t.string :phone
  t.string :code
  t.string :transport, null: false, default: "plain" # thecore_auth_commons 3.16.0 (AUTH-078)
  t.text :ca_certificate
  t.timestamps
end

# thecore_backend_commons gives every ApplicationRecord `has_rich_text :rich_content`, so destroying
# any record (a SavedFilter from load_filters, UIRA-019) deletes its rich text and that text's
# attachments. Columns mirror Rails' own Action Text and Active Storage migrations.
ActiveRecord::Base.connection.create_table(:active_storage_blobs, force: true) do |t|
  t.string :key, null: false
  t.string :filename, null: false
  t.string :content_type
  t.text :metadata
  t.string :service_name, null: false
  t.bigint :byte_size, null: false
  t.string :checksum
  t.datetime :created_at, null: false
  t.index [:key], unique: true
end

ActiveRecord::Base.connection.create_table(:active_storage_attachments, force: true) do |t|
  t.string :name, null: false
  t.references :record, null: false, polymorphic: true, index: false
  t.references :blob, null: false
  t.datetime :created_at, null: false
  t.index %i[record_type record_id name blob_id], name: :index_active_storage_attachments_uniqueness, unique: true
end

ActiveRecord::Base.connection.create_table(:active_storage_variant_records, force: true) do |t|
  t.belongs_to :blob, null: false, index: false
  t.string :variation_digest, null: false
  t.index %i[blob_id variation_digest], name: :index_active_storage_variant_records_uniqueness, unique: true
end

ActiveRecord::Base.connection.create_table(:action_text_rich_texts, force: true) do |t|
  t.string :name, null: false
  t.text :body
  t.references :record, null: false, polymorphic: true, index: false
  t.timestamps
  t.index %i[record_type record_id name], name: :index_action_text_rich_texts_uniqueness, unique: true
end
