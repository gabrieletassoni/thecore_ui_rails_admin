# frozen_string_literal: true

require 'test_helper'
require_relative 'support/rails_admin_request_tables'

# RailsAdmin config of thecore_settings' Setting (docs/BEHAVIOUR_INVENTORY.md, seam "Settings
# RailsAdmin config"), moved here from thecore_settings (thecore ADR 0014 kind A, #23): a Secret
# setting (a key naming a password, token, private key...) never shows its value in RailsAdmin.
class SettingsRailsAdminTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  MODEL_NAME = 'thecore_settings~setting'

  setup do
    sign_in User.create!(email: 'admin@example.com', password: 'Sup3r$ecret', password_confirmation: 'Sup3r$ecret',
                         admin: true)
    # The Dummy app has no asset pipeline: render the inner layout (docs/agents/test-infrastructure.md).
    @original_layout = RailsAdmin::MainController._layout
    RailsAdmin::MainController.layout 'rails_admin/content'

    @stored = ThecoreSettings::Setting.create!(ns: 'smtp', key: 'password', raw: 's3cret')
    @empty = ThecoreSettings::Setting.create!(ns: 'smtp', key: 'api_key', raw: '')
    @plain = ThecoreSettings::Setting.create!(ns: 'smtp', key: 'user_name', raw: 'mailer')
  end

  teardown { RailsAdmin::MainController.layout @original_layout }

  test 'SET-007 the list shows a stored secret as dots, an empty one as a dash, a plain value as is' do
    get rails_admin.index_path(model_name: MODEL_NAME)

    assert_response :success
    assert_select 'td.raw_field', count: 3
    assert_select 'td.raw_field', text: '••••••••', count: 1
    assert_select 'td.raw_field', text: '-', count: 1
    assert_select 'td.raw_field', text: 'mailer', count: 1
    assert_not_includes response.body, 's3cret'
  end

  test 'SET-007 the export masks a stored secret' do
    post rails_admin.export_path(model_name: MODEL_NAME, format: :csv),
         params: { csv: 'CSV', schema: { only: %w[key raw] }, csv_options: { generator: { col_sep: ',' } } }

    assert_response :success
    assert_includes response.body, 'password,••••••••'
    assert_includes response.body, 'user_name,mailer'
    assert_not_includes response.body, 's3cret'
  end

  test 'SET-008 the edit form of a stored secret is an empty password field with the keep placeholder' do
    get rails_admin.edit_path(model_name: MODEL_NAME, id: @stored.id)

    assert_response :success
    assert_select "input[type=password][name='thecore_settings_setting[raw]'][autocomplete='new-password']" do |inputs|
      assert_nil inputs.first['value']
      assert_equal 'Set: leave empty to keep it', inputs.first['placeholder']
    end
    assert_not_includes response.body, 's3cret'
  end

  test 'SET-008 the edit form of an empty secret has no placeholder' do
    get rails_admin.edit_path(model_name: MODEL_NAME, id: @empty.id)

    assert_response :success
    assert_select "input[type=password][name='thecore_settings_setting[raw]']" do |inputs|
      assert_nil inputs.first['placeholder']
    end
  end
end
