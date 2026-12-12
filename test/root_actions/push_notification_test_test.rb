# frozen_string_literal: true

require 'test_helper'
require 'minitest/mock'
require_relative '../support/rails_admin_request_tables'

PUSH_MIGRATIONS = Dir[File.join(Gem.loaded_specs['thecore_backend_commons'].full_gem_path, 'db/migrate/*push*.rb')]
PUSH_MIGRATIONS.each { |file| require file }

# push_notification_test sends a test Web Push to the subscribers an admin picks (UIRA-017, #28).
# The push tables come from thecore_backend_commons' own migrations, run inside the test's
# transaction; PushNotificationService.dispatch (the Web Push boundary) is stubbed.
class PushNotificationTestActionTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  setup do
    ActiveRecord::Migration.suppress_messages do
      PUSH_MIGRATIONS.each { |file| File.basename(file, '.rb').sub(/\A\d+_/, '').camelize.constantize.new.migrate(:up) }
    end
    [PushSubscriber, PushMessage].each(&:reset_column_information)
    sign_in User.create!(email: 'admin@example.com', password: 'Sup3r$ecret', password_confirmation: 'Sup3r$ecret',
                         admin: true)
    bob = User.create!(email: 'bob@example.com', password: 'Sup3r$ecret', password_confirmation: 'Sup3r$ecret')
    @active = PushSubscriber.create!(user: bob, endpoint: 'https://push.example.com/active')
    @expired = PushSubscriber.create!(user: bob, endpoint: 'https://push.example.com/expired', expired_at: 1.day.ago)
  end

  # POSTs the form with +ids+ and answers the subscribers dispatch was called for.
  def send_test(ids, title: ' Hi ', body: 'b')
    dispatched = []
    record = ->(subscriber, _message) { dispatched << subscriber }
    ThecoreBackendCommons::PushNotificationService.stub(:dispatch, record) do
      post rails_admin.push_notification_test_path,
           params: { title: title, body: body, url: '', subscriber_ids: ids }
    end
    dispatched
  end

  test 'UIRA-017 one trimmed message is stored and dispatched for each selected active subscriber' do
    dispatched = send_test([@active.id, 0, -1, 'x', 999_999])

    assert_redirected_to rails_admin.push_notification_test_path
    assert_equal 'Sent test notification to 1 subscriber(s)', flash[:success]
    assert_equal [@active], dispatched
    assert_equal [['Hi', 'b', nil, nil]], @active.push_messages.pluck(:title, :body, :url, :icon)
  end

  test 'UIRA-017 an expired subscriber whose id is posted is neither sent to nor counted' do
    dispatched = send_test([@active.id, @expired.id])

    assert_equal 'Sent test notification to 1 subscriber(s)', flash[:success]
    assert_equal [@active], dispatched
    assert_equal 0, @expired.push_messages.count
  end

  test 'UIRA-017 with no subscriber selected nothing is sent' do
    dispatched = send_test([])

    assert_equal 'Sent test notification to 0 subscriber(s)', flash[:success]
    assert_empty dispatched
    assert_equal 0, PushMessage.count
  end
end
