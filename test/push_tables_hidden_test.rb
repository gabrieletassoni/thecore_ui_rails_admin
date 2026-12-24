# frozen_string_literal: true

require 'test_helper'
require_relative 'support/push_tables_reset'

# PushMessage and PushSubscriber are technical tables: out of the RailsAdmin menu (UIRA-044, #44).
# The Dummy app has no push tables: built here with the columns the concerns configure, inside the
# test's transaction.
class PushTablesHiddenTest < ActiveSupport::TestCase
  include PushTablesReset

  setup do
    connection = ActiveRecord::Base.connection
    connection.create_table(:push_subscribers, force: true) do |t|
      t.string :endpoint
      t.string :p256dh
      t.string :auth
      t.timestamps
    end
    connection.create_table(:push_messages, force: true) do |t|
      t.string :title
      t.timestamps
    end
    [PushSubscriber, PushMessage].each(&:reset_column_information)
  end

  test 'UIRA-044 PushSubscriber and PushMessage are not in the RailsAdmin menu' do
    assert_not RailsAdmin.config(PushSubscriber).visible?
    assert_not RailsAdmin.config(PushMessage).visible?
  end
end
