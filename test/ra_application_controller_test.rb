# frozen_string_literal: true

require 'test_helper'
require 'open3'

# ConcernRAApplicationController in the host's controllers, and the RailsAdmin concerns of the auth
# models (UIRA-061, UIRA-062; #43, #45, #46; pair of thecore_ui_commons UIC-029/UIC-031).
class RaApplicationControllerTest < ActiveSupport::TestCase
  CLEAN_ENV = { 'RAILS_ENV' => 'development', 'JUNIT_REPORT_DIR' => nil, 'RUBYOPT' => nil }.freeze

  # What this gem includes into each class (to_prepare).
  INCLUDES = {
    'ApplicationController' => 'ConcernRAApplicationController',
    'RailsAdmin::ApplicationController' => 'ConcernRAApplicationController',
    'Role' => 'ThecoreUiRailsAdminRoleConcern',
    'User' => 'ThecoreUiRailsAdminUserConcern',
    'RoleUser' => 'ThecoreUiRailsAdminRoleUserConcern',
    'PushSubscriber' => 'ThecoreUiRailsAdminPushSubscriberConcern',
    'PushMessage' => 'ThecoreUiRailsAdminPushMessageConcern',
    'Action' => 'ThecoreUiRailsAdminActionConcern',
    'PermissionRole' => 'ThecoreUiRailsAdminPermissionRoleConcern',
    'Permission' => 'ThecoreUiRailsAdminPermissionConcern',
    'Predicate' => 'ThecoreUiRailsAdminPredicateConcern',
    'Target' => 'ThecoreUiRailsAdminTargetConcern',
    'ThecoreSettings::Setting' => 'ThecoreUiRailsAdminSettingsConcern',
    'LdapServer' => 'ThecoreUiRailsAdminLdapServerConcern'
  }.freeze

  # A controller of the host app, as InfoController or any other inheriting ApplicationController.
  class HostController < ApplicationController
    def index; end
  end

  test 'UIRA-061 after_sign_in_path_for is not an action of the host controllers' do
    assert_equal Set['index'], HostController.action_methods
    assert_not_includes InfoController.action_methods, 'after_sign_in_path_for'
    assert_not_includes RailsAdmin::MainController.action_methods, 'after_sign_in_path_for'
    assert ApplicationController.private_method_defined?(:after_sign_in_path_for)
  end

  # Development reloads the controllers and the engines' models: what this gem includes into them
  # must come back with them.
  test 'UIRA-062 the controller and model concerns survive a code reload' do
    models = INCLUDES.keys - ['ApplicationController', 'RailsAdmin::ApplicationController']
    script = <<~RUBY
      configured = -> { #{models.inspect} & RailsAdmin::Config.registry.keys.map(&:to_s) }
      before = configured.call
      Rails.application.reloader.reload!
      included = #{INCLUDES.to_a.inspect}.to_h { |klass, concern| [klass, klass.constantize.include?(concern.constantize)] }
      print JSON.generate(included: included, configured_before: before, configured_after: configured.call)
    RUBY
    dummy = File.expand_path('dummy', __dir__)

    output, status = Open3.capture2e(CLEAN_ENV, 'bin/rails', 'runner', script, chdir: dummy)

    assert status.success?, output
    result = JSON.parse(output.lines.last.to_s)
    assert_equal INCLUDES.transform_values { true }, result['included']
    # RailsAdmin resets its configuration (its registry) at a reload: each model's must be back. User
    # is left out: the Dummy app preloads it (test-infrastructure.md), so it is not reloaded here,
    # while in a host it is thecore_auth_commons' reloadable model, configured again by its include.
    assert_equal models, result['configured_before']
    assert_equal models - ['User'], result['configured_after'] - ['User']
  end
end
