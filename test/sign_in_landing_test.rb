# frozen_string_literal: true

require 'test_helper'
require_relative 'support/rails_admin_request_tables'
require_relative 'support/test_users'
require_relative 'support/stub_ability'

# Where a user lands after signing in (UIRA-038, #37).
class SignInLandingTest < ActionDispatch::IntegrationTest
  include TestUsers
  include StubAbility

  # What a role (thecore_auth_commons) grants a user who is not an admin: RailsAdmin, its dashboard, the
  # jobs monitor and the User model, not `manage :all`.
  class RoleAbility
    include CanCan::Ability

    def initialize(_user)
      can :access, :rails_admin
      can :read, %i[dashboard active_job_monitor]
      can :manage, User
    end
  end

  # A role that opens RailsAdmin's dashboard only.
  class DashboardOnly
    include CanCan::Ability

    def initialize(_user)
      can :access, :rails_admin
      can :read, :dashboard
    end
  end

  # A role that opens RailsAdmin but no root action.
  class NoRootAction
    include CanCan::Ability

    def initialize(_user) = can(:access, :rails_admin)
  end

  setup { create_user('rosa@example.com') }

  def sign_in_rosa
    post user_session_path, params: { user: { email: 'rosa@example.com', password: TestUsers::PASSWORD } }
  end

  # Asks for /app/user without a session, so Devise stores it, then signs in.
  def sign_in_rosa_from_user_list
    get rails_admin.index_path(model_name: 'user')
    assert_redirected_to new_user_session_path
    sign_in_rosa
  end

  def landing_setting(action)
    ThecoreSettings::Setting.create!(ns: 'main', key: 'after_sign_in_redirect_to_root_action', raw: action)
  end

  test 'UIRA-038 a role user goes back to the page they asked for before signing in' do
    with_ability(RoleAbility) { sign_in_rosa_from_user_list }

    assert_redirected_to rails_admin.index_path(model_name: 'user')
  end

  test 'UIRA-038 the asked page wins over the landing setting' do
    landing_setting('active_job_monitor')

    with_ability(RoleAbility) { sign_in_rosa_from_user_list }

    assert_redirected_to rails_admin.index_path(model_name: 'user')
  end

  test 'UIRA-038 with no asked page a role user lands on the dashboard' do
    with_ability(RoleAbility) { sign_in_rosa }

    assert_redirected_to rails_admin.dashboard_path
  end

  test 'UIRA-038 with no asked page the landing setting names the page' do
    landing_setting('active_job_monitor')

    with_ability(RoleAbility) { sign_in_rosa }

    assert_redirected_to rails_admin.active_job_monitor_path
  end

  test 'UIRA-038 an asked page the user may not open is still refused' do
    with_ability(DashboardOnly) do
      sign_in_rosa_from_user_list
      assert_redirected_to rails_admin.index_path(model_name: 'user')

      follow_redirect! # its Referer is the sign-in page, as in a browser
    end

    # Refused like any forbidden page (UIRA-036): back to the Referer with the denial message.
    assert_redirected_to '/users/sign_in'
    assert_equal 'You are not authorized to access this page.', flash[:alert]
  end

  test 'UIRA-038 a user who may open no root action is signed out' do
    with_ability(NoRootAction) { sign_in_rosa }

    assert_redirected_to '/'
    assert_equal 'Your user is not authorized to access any page.', flash[:alert]
  end
end
