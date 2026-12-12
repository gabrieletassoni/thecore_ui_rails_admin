# frozen_string_literal: true

require 'test_helper'
require_relative '../support/rails_admin_request_tables'

# The "Import LDAP users" action on the LDAP servers list (UIRA-058, #42): enqueues thecore_auth_commons'
# BackgroundLdapImportJob for admins.
class ImportLdapUsersActionTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers
  include ActiveJob::TestHelper

  setup do
    @original_layout = RailsAdmin::MainController._layout
    RailsAdmin::MainController.layout 'rails_admin/content'
  end

  teardown { RailsAdmin::MainController.layout @original_layout }

  test 'UIRA-058 an admin sees what the import does, and a POST enqueues it' do
    sign_in user('admin@example.com', admin: true)

    get rails_admin.import_ldap_users_path(model_name: 'ldap_server')
    assert_response :success
    assert_includes response.body, I18n.t('admin.actions.import_ldap_users.submit')

    assert_enqueued_with(job: BackgroundLdapImportJob) do
      post rails_admin.import_ldap_users_path(model_name: 'ldap_server')
    end
    assert_redirected_to rails_admin.index_path(model_name: 'ldap_server')
    assert_equal 303, response.status
    assert_equal I18n.t('admin.actions.import_ldap_users.queued'), flash[:success]
  end

  test 'UIRA-058 the action is offered only on the LDAP servers list' do
    sign_in user('admin@example.com', admin: true)

    get rails_admin.import_ldap_users_path(model_name: 'role')

    assert_not_equal 200, response.status
  end

  test 'UIRA-058 a user without the ability is refused and nothing is enqueued' do
    sign_in user('worker@example.com')

    assert_no_enqueued_jobs { post rails_admin.import_ldap_users_path(model_name: 'ldap_server') }
    assert_not_equal 303, response.status
  end

  private

  def user(email, admin: false)
    User.create!(email: email, password: 'Sup3r$ecret', password_confirmation: 'Sup3r$ecret', admin: admin)
  end
end
