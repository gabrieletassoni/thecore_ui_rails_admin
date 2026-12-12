# frozen_string_literal: true

require 'test_helper'
require 'minitest/mock'
require_relative 'support/rails_admin_request_tables'
require_relative 'support/test_users'

# Where a user lands after signing in (UIRA-038) and the app name RailsAdmin shows (UIRA-039), #37.
class SignInLandingTest < ActionDispatch::IntegrationTest
  include TestUsers

  # What a role (thecore_auth_commons) grants a user who is not an admin: RailsAdmin, its dashboard and
  # the User model, not `manage :all`.
  class RoleAbility
    include CanCan::Ability

    def initialize(_user)
      can :access, :rails_admin
      can :read, :dashboard
      can :manage, User
    end
  end

  def as_role_user(&)
    Ability.stub(:new, ->(user) { RoleAbility.new(user) }, &)
  end

  def sign_in_as(email)
    post user_session_path, params: { user: { email: email, password: 'Sup3r$ecret' } }
  end

  test 'UIRA-038 a role user goes back to the page they asked for before signing in' do
    create_user('rosa@example.com')

    as_role_user do
      get rails_admin.index_path(model_name: 'user')
      assert_redirected_to new_user_session_path

      sign_in_as('rosa@example.com')
    end

    assert_redirected_to rails_admin.index_path(model_name: 'user')
  end

  test 'UIRA-038 a role user who asked for no page lands on the dashboard' do
    create_user('rosa@example.com')

    as_role_user { sign_in_as('rosa@example.com') }

    assert_redirected_to rails_admin.dashboard_path
  end

  # RailsAdmin's main app name, with ENV["APP_NAME"] set to +env+ for the call.
  def app_name(env: nil)
    original = ENV.fetch('APP_NAME', nil)
    ENV['APP_NAME'] = env
    RailsAdmin::Config.main_app_name.call(nil)
  ensure
    ENV['APP_NAME'] = original
  end

  test 'UIRA-039 the app name is the main.app_name setting' do
    ThecoreSettings::Setting.create!(ns: 'main', key: 'app_name', raw: 'SetApp')

    assert_equal ['SetApp', ''], app_name(env: 'EnvApp')
  end

  test 'UIRA-039 without the setting the app name is APP_NAME' do
    assert_equal ['EnvApp', ''], app_name(env: 'EnvApp')
  end

  test 'UIRA-039 without the setting and APP_NAME the app name is Thecore' do
    assert_equal ['Thecore', ''], app_name
  end
end
