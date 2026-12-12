# frozen_string_literal: true

require 'test_helper'
require_relative '../support/rails_admin_request_tables'

Dir[File.expand_path('../../db/migrate/*user_preferences*.rb', __dir__)].each { |file| require file }

# general_computation is the export screen's backend for its default fields (UIRA-008), and nothing
# else: only the signed-in user's own UserPreference (UIRA-011), only the upsert and load verbs over
# GET and POST (UIRA-012). #26.
class GeneralComputationActionTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  ACCEPT_JSON = { 'Accept' => 'application/json' }.freeze
  JSON_HEADERS = ACCEPT_JSON.merge('Content-Type' => 'application/json').freeze

  setup do
    ActiveRecord::Migration.suppress_messages do
      CreateUserPreferences.new.migrate(:up)
      AddUniqueIndexToUserPreferences.new.migrate(:up)
    end
    UserPreference.reset_column_information
    @ann = create_user('ann@example.com', admin: true)
    @bob = create_user('bob@example.com')
    sign_in @ann
  end

  def create_user(email, admin: false)
    User.create!(email: email, password: 'Sup3r$ecret', password_confirmation: 'Sup3r$ecret', admin: admin)
  end

  # A JSON POST, as the export screen's Save Selected Fields as Default sends it.
  def post_json(verb, finders, fields = {}, model: 'UserPreference')
    post rails_admin.general_computation_path,
         params: { verb: verb, model: model, finders: finders, fields: fields }.to_json,
         headers: JSON_HEADERS
  end

  def post_upsert(finders, fields, model: 'UserPreference')
    post_json('upsert', finders, fields, model: model)
  end

  # A GET with query-string params, as the export screen's preload sends it.
  def get_load(finders, model: 'UserPreference')
    get rails_admin.general_computation_path,
        params: { verb: 'load', model: model, finders: finders },
        headers: ACCEPT_JSON
  end

  def values_of(user)
    UserPreference.where(user: user, name: 'export_User').pluck(:value)
  end

  test "UIRA-008 upsert saves the signed-in user's preference, whatever user_id the request names" do
    post_upsert({ user_id: @bob.id, name: 'export_User' }, { value: ['schema_email'] })

    assert_response :ok
    assert_equal({ 'message' => 'User preference saved' }, response.parsed_body)
    assert_equal [['schema_email']], values_of(@ann)
    assert_empty values_of(@bob)
  end

  test 'UIRA-008 a second upsert updates the same row, and only its value' do
    post_upsert({ name: 'export_User' }, { value: ['schema_email'] })
    post_upsert({ name: 'export_User' }, { value: ['schema_name'], user_id: @bob.id, name: 'export_Role' })

    assert_response :ok
    assert_equal [['schema_name']], values_of(@ann)
    assert_equal 1, UserPreference.count
  end

  test "UIRA-008 load answers the signed-in user's preference, never another user's" do
    UserPreference.create!(user: @bob, name: 'export_User', value: ['schema_admin'])
    UserPreference.create!(user: @ann, name: 'export_User', value: ['schema_email'])

    get_load({ user_id: @bob.id, name: 'export_User' })

    assert_response :ok
    assert_equal ['schema_email'], response.parsed_body.dig('message', 'value')
  end

  test 'UIRA-008 load answers 404 when the signed-in user has no such preference' do
    UserPreference.create!(user: @bob, name: 'export_User', value: ['schema_admin'])

    get_load({ user_id: @bob.id, name: 'export_User' })

    assert_response :not_found
    assert_equal({ 'message' => 'No message' }, response.parsed_body)
  end

  test 'UIRA-011 an upsert on another model is refused with 403 and changes nothing' do
    post_upsert({ email: 'ann@example.com' }, { admin: false, locale: 'it' }, model: 'User')

    assert_response :forbidden
    assert_equal({ 'message' => 'Forbidden' }, response.parsed_body)
    @ann.reload
    assert @ann.admin
    assert_equal 'en', @ann.locale
    assert_equal 0, UserPreference.count
  end

  test 'UIRA-011 a load on another model is refused with 403' do
    get_load({ email: 'bob@example.com' }, model: 'User')

    assert_response :forbidden
    assert_equal({ 'message' => 'Forbidden' }, response.parsed_body)
  end

  test 'UIRA-012 an unknown verb is refused with 400 and changes nothing' do
    UserPreference.create!(user: @ann, name: 'export_User', value: ['schema_email'])

    post_json('destroy', { name: 'export_User' }, { value: ['schema_name'] })

    assert_response :bad_request
    assert_equal({ 'message' => 'Unknown verb' }, response.parsed_body)
    assert_equal [['schema_email']], values_of(@ann)
  end

  test 'UIRA-012 only GET and POST reach the action' do
    %i[put patch delete].each do |verb|
      process verb, rails_admin.general_computation_path,
              params: { verb: 'upsert', model: 'UserPreference', finders: { name: 'export_User' },
                        fields: { value: ['schema_email'] } }.to_json,
              headers: JSON_HEADERS

      assert_response :not_found, "#{verb.upcase} should not be routed"
    end
    assert_equal 0, UserPreference.count
  end

  test 'UIRA-012 an HTML GET still renders the General Computation page' do
    original_layout = RailsAdmin::MainController._layout
    RailsAdmin::MainController.layout 'rails_admin/content'
    get rails_admin.general_computation_path

    assert_response :ok
    assert_includes response.body, 'General Computation'
  ensure
    RailsAdmin::MainController.layout original_layout
  end
end
