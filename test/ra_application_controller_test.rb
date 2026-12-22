# frozen_string_literal: true

require 'test_helper'
require 'open3'

# ConcernRAApplicationController in the host's controllers, and the RailsAdmin concerns of the auth
# models (UIRA-061, UIRA-062; #43, #45, #46; pair of thecore_ui_commons UIC-029/UIC-031).
class RaApplicationControllerTest < ActiveSupport::TestCase
  CLEAN_ENV = { 'RAILS_ENV' => 'development', 'JUNIT_REPORT_DIR' => nil, 'RUBYOPT' => nil }.freeze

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
    checks = {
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
    }
    probe = checks.map { |klass, concern| "#{klass}.include?(#{concern})" }.join(', ')
    script = "Rails.application.reloader.reload!; print [#{probe}].inspect"
    dummy = File.expand_path('dummy', __dir__)

    output, status = Open3.capture2e(CLEAN_ENV, 'bin/rails', 'runner', script, chdir: dummy)

    assert status.success?, output
    assert_equal checks.transform_values { true }, checks.keys.zip(eval(output.lines.last.to_s)).to_h # rubocop:disable Security/Eval
  end
end
