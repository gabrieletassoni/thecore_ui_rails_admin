# frozen_string_literal: true

require 'test_helper'
require 'minitest/mock'
require_relative '../support/push_tables_reset'
require_relative '../support/rails_admin_request_tables'
require_relative '../support/test_users'

Dir[File.join(Gem.loaded_specs['thecore_backend_commons'].full_gem_path, 'db/migrate/*push*.rb')].each do |file|
  require file
end

# push_notification_test sends a test Web Push to the subscribers an admin picks (UIRA-017, #28).
# The push tables come from thecore_backend_commons' own migrations, run inside the test's
# transaction; PushNotificationService.dispatch (the Web Push boundary) is stubbed.
class PushNotificationTestActionTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers
  include PushTablesReset
  include TestUsers

  # thecore_backend_commons' push tables, in migration order.
  PUSH_MIGRATIONS = [CreatePushSubscribers, CreatePushMessages, AddSenderUserIdToPushMessages,
                     AddMessageTypeToPushMessages, AddTimeZoneColumnsToPushMessages].freeze

  setup do
    ActiveRecord::Migration.suppress_messages do
      PUSH_MIGRATIONS.each { |migration| migration.new.migrate(:up) }
    end
    [PushSubscriber, PushMessage].each(&:reset_column_information)
    sign_in create_user('admin@example.com', admin: true)
    bob = create_user('bob@example.com')
    @active = PushSubscriber.create!(user: bob, endpoint: 'https://push.example.com/active')
    @expired = PushSubscriber.create!(user: bob, endpoint: 'https://push.example.com/expired', expired_at: 1.day.ago)
  end

  # POSTs the form with +ids+ and answers the [subscriber, message] pairs dispatch was called with.
  def send_test(ids)
    dispatched = []
    record = ->(subscriber, message) { dispatched << [subscriber, message] }
    ThecoreBackendCommons::PushNotificationService.stub(:dispatch, record) do
      post rails_admin.push_notification_test_path,
           params: { title: ' Hi ', body: 'b', url: '', subscriber_ids: ids }
    end
    dispatched
  end

  test 'UIRA-017 one trimmed message is stored and dispatched for each selected active subscriber' do
    dispatched = send_test([@active.id, @expired.id, 0, -1, 'x', 999_999])

    assert_redirected_to rails_admin.push_notification_test_path
    assert_equal 'Sent test notification to 1 subscriber(s)', flash[:success]
    assert_equal [[@active, @active.push_messages.sole]], dispatched
    assert_equal [['Hi', 'b', nil, nil]], @active.push_messages.pluck(:title, :body, :url, :icon)
    assert_equal 1, PushMessage.count
  end

  test 'UIRA-017 an expired subscriber whose id is posted is neither sent to nor counted' do
    dispatched = send_test([@active.id, @expired.id])

    assert_equal 'Sent test notification to 1 subscriber(s)', flash[:success]
    assert_equal [@active], dispatched.map(&:first)
    assert_equal 0, @expired.push_messages.count
  end

  test 'UIRA-017 with no subscriber selected nothing is sent' do
    dispatched = send_test([])

    assert_equal 'Sent test notification to 0 subscriber(s)', flash[:success]
    assert_empty dispatched
    assert_equal 0, PushMessage.count
  end
end
