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

  # After a reload only: the configuration after_initialize applied at boot (UIRA-063, #48).
  ThecoreUiRailsAdmin.reapply_rails_admin_config
end

Rails.application.configure do
  config.after_initialize do
    puts "ThecoreUiRailsAdmin after_initialize"

    ThecoreUiRailsAdmin.apply_base_rails_admin_config

    require 'root_actions/general_computation'
    require 'root_actions/active_job_monitor'
    require 'root_actions/push_notification_test'
    require 'member_actions/change_password'
    require 'member_actions/test_ldap_server'
    require 'collection_actions/import_ldap_users'
    require 'collection_actions/save_filters'
    require 'collection_actions/load_filters'
    ThecoreUiRailsAdmin.mark_rails_admin_configured
  end
end

# In development RailsAdmin resets its whole configuration before every code reload
# (RailsAdmin::Config.reload!) and loads only the host's config/initializers/rails_admin.rb. This flag
# tells the to_prepare block above that it must apply this gem's again (UIRA-063, #48). Production
# and test never reload, so they never get here.
ActiveSupport::Reloader.before_class_unload { ThecoreUiRailsAdmin.note_rails_admin_reset }
