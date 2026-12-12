# frozen_string_literal: true

require 'test_helper'
require 'minitest/mock'
require_relative 'support/rails_admin_request_tables'

# The app name RailsAdmin shows (UIRA-039, #37).
class MainAppNameTest < ActiveSupport::TestCase
  # RailsAdmin's main app name, with ENV["APP_NAME"] set to +env+ for the call.
  def app_name(env: nil)
    original = ENV.fetch('APP_NAME', nil)
    ENV['APP_NAME'] = env
    RailsAdmin::Config.main_app_name.call(nil)
  ensure
    ENV['APP_NAME'] = original
  end

  def app_name_setting(raw)
    ThecoreSettings::Setting.create!(ns: 'main', key: 'app_name', raw: raw)
  end

  test 'UIRA-039 the app name is the main.app_name setting' do
    app_name_setting('SetApp')

    assert_equal ['SetApp', ''], app_name(env: 'EnvApp')
  end

  test 'UIRA-039 without the setting the app name is APP_NAME' do
    assert_equal ['EnvApp', ''], app_name(env: 'EnvApp')
  end

  test 'UIRA-039 without the setting and APP_NAME the app name is Thecore' do
    assert_equal ['Thecore', ''], app_name
  end

  test 'UIRA-039 a blank setting and a blank APP_NAME give Thecore' do
    app_name_setting('')

    assert_equal ['Thecore', ''], app_name(env: '')
  end

  test 'UIRA-039 a setting that cannot be read counts as missing' do
    unreadable = ->(*) { raise ActiveRecord::StatementInvalid, 'no thecore_settings table' }

    ThecoreSettings::Setting.stub(:where, unreadable) do
      assert_equal ['EnvApp', ''], app_name(env: 'EnvApp')
      assert_equal ['Thecore', ''], app_name
    end
  end
end
