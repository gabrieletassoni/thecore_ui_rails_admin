# to_prepare runs at boot (before after_initialize) and after every code reload in development, which
# rebuilds the controllers and the engines' models without what this gem includes into them
# (UIRA-062; #43, #46; as thecore_ui_commons does for its own concern, UIC-031).
Rails.application.config.to_prepare do
  ## Rails Admin
  # parent_controller= first: when RailsAdmin's controllers are already loaded it removes and
  # reloads them, throwing away anything included or registered before. It is here, not in
  # after_initialize, because the includes below load RailsAdmin::ApplicationController.
  # ConcernCommonApplicationController stays out of RailsAdmin: its `protect_from_forgery
  # prepend: true` (:null_session) would replace RailsAdmin's own `with: :exception`, and its
  # AccessDenied redirect to the sign-in page loses the message (handle_access_denied below).
  require "rails_admin_abstract_controller"
  RailsAdmin::Config.parent_controller = "::RailsAdminAbstractController"
  ApplicationController.include ConcernRAApplicationController
  RailsAdmin::ApplicationController.include ConcernRAApplicationController
  RailsAdmin::ApplicationController.rescue_from CanCan::AccessDenied, with: :handle_access_denied

  Role.include ThecoreUiRailsAdminRoleConcern
  User.include ThecoreUiRailsAdminUserConcern
  RoleUser.include ThecoreUiRailsAdminRoleUserConcern
  PushSubscriber.include ThecoreUiRailsAdminPushSubscriberConcern
  PushMessage.include ThecoreUiRailsAdminPushMessageConcern
  Action.include ThecoreUiRailsAdminActionConcern
  PermissionRole.include ThecoreUiRailsAdminPermissionRoleConcern
  Permission.include ThecoreUiRailsAdminPermissionConcern
  Predicate.include ThecoreUiRailsAdminPredicateConcern
  Target.include ThecoreUiRailsAdminTargetConcern
  if ThecoreSettings::Setting.include?(ThecoreUiRailsAdminSettingsConcern)
    # Not reloaded (thecore_settings requires it): give RailsAdmin back its configuration.
    ThecoreUiRailsAdminSettingsConcern.configure_rails_admin(ThecoreSettings::Setting)
  else
    ThecoreSettings::Setting.include ThecoreUiRailsAdminSettingsConcern
  end
  LdapServer.include ThecoreUiRailsAdminLdapServerConcern
end

Rails.application.configure do
  config.after_initialize do
    puts "ThecoreUiRailsAdmin after_initialize"

    ### More at https://github.com/sferik/rails_admin/wiki/Base-configuration
    ## == Devise ==
    RailsAdmin::Config.authenticate_with do
      warden.authenticate! scope: :user
    end
    RailsAdmin::Config.current_user_method(&:current_user)

    ## == Cancan ==
    RailsAdmin::Config.authorize_with :cancancan

    # The main.app_name setting, else APP_NAME, else "Thecore", also when the setting can't be read (UIRA-039).
    RailsAdmin::Config.main_app_name = Proc.new do |_controller|
      setting = (ThecoreSettings::Setting.where(ns: :main, key: :app_name).pluck(:raw).first rescue nil)
      [setting.presence || ENV["APP_NAME"].presence || "Thecore", ""]
    end

    RailsAdmin::Config.show_gravatar = false

    RailsAdmin::Config.label_methods.unshift(:display_name)

    RailsAdmin::Config.excluded_models << ActionText::RichText
    RailsAdmin::Config.excluded_models << ActionText::EncryptedRichText
    RailsAdmin::Config.excluded_models << ActiveStorage::Blob
    RailsAdmin::Config.excluded_models << ActiveStorage::Attachment
    RailsAdmin::Config.excluded_models << ActiveStorage::VariantRecord
    RailsAdmin::Config.excluded_models << ActionMailbox::InboundEmail
    # model_driven_api's JWT bookkeeping, excluded by name: model_driven_api is not a dependency, so
    # no constant of it is referenced here (docs/BEHAVIOUR_INVENTORY.md, Optional integrations).
    RailsAdmin::Config.excluded_models << "UsedToken"
    # thecore_auth_commons' email one-time codes: internal state of the OTP flow, nobody administers
    # them row by row (UIRA-056, #40). By name, as for UsedToken, so older auth_commons still loads.
    RailsAdmin::Config.excluded_models << "OtpChallenge"
    # Solid Queue and Solid Cable tables are internals of the job queue and of Action Cable: the jobs
    # are watched from the Jobs root action (Mission Control at /jobs), never row by row (#24). The
    # names come from the gems' app/models, the same files RailsAdmin builds its model list from, so
    # a model added by a new Solid Queue release stays hidden too.
    %w[solid_queue solid_cable].each do |gem_name|
      spec = Gem.loaded_specs[gem_name] or next
      models_dir = File.join(spec.full_gem_path, "app", "models")
      Dir[File.join(models_dir, gem_name, "**", "*.rb")].each do |file|
        RailsAdmin::Config.excluded_models << file.delete_prefix("#{models_dir}/").delete_suffix(".rb").camelize
      end
    end

    RailsAdmin::Config::Actions::Export.include ExportConcern
    RailsAdmin::Config::Actions::BulkDelete.include BulkDeleteConcern

    # Force RailsAdmin::Config::Actions to initialize its base action list
    # (Dashboard, Index, Show, Edit, ...) before any custom action below
    # registers itself. `RailsAdmin::Config::Actions.add_action`'s
    # `@@actions ||= []` means whichever caller touches `@@actions` first
    # decides whether the base actions ever get added at all -- if a custom
    # `add_action` runs first (as can happen when route drawing is lazy,
    # e.g. outside a request/eager-loaded boot), the base actions are
    # silently skipped for the rest of the process, breaking every
    # `edit_path`/`index_path`/... helper call. Calling `.all` here is a
    # no-op once already initialized, so this is safe regardless of order
    # elsewhere.
    RailsAdmin::Config::Actions.all

    require 'root_actions/general_computation'
    require 'root_actions/active_job_monitor'
    require 'root_actions/push_notification_test'
    require 'member_actions/change_password'
    require 'member_actions/test_ldap_server'
    require 'collection_actions/import_ldap_users'
    require 'collection_actions/save_filters'
    require 'collection_actions/load_filters'
  end
end
