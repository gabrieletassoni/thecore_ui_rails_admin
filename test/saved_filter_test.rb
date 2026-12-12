# frozen_string_literal: true

require 'test_helper'
require_relative 'support/rails_admin_request_tables'
require_relative 'support/test_users'

# Destroying a user cascades to every association other gems give User: their tables are built
# from those gems' own migrations, inside the test's transaction.
Dir[File.expand_path('../db/migrate/*user_preferences*.rb', __dir__),
    File.join(Gem.loaded_specs['thecore_backend_commons'].full_gem_path, 'db/migrate/*push*.rb')].each do |file|
  require file
end

# SavedFilter model seam (docs/BEHAVIOUR_INVENTORY.md): a filter needs a model, a name and a query.
class SavedFilterTest < ActiveSupport::TestCase
  include TestUsers

  def filter(**attributes)
    SavedFilter.new(abstract_model_name: 'User', name: 'Admins', query_string: 'f[admin][1][v]=true', **attributes)
  end

  test 'UIRA-018 a filter without a model is invalid' do
    saved_filter = filter(abstract_model_name: nil)

    assert_not saved_filter.valid?
    assert_equal ["Abstract model name can't be blank"], saved_filter.errors.full_messages
  end

  test 'UIRA-018 a filter without a name and a query is invalid with both messages' do
    saved_filter = filter(name: '', query_string: nil)

    assert_not saved_filter.valid?
    assert_equal ["Name can't be blank", "Query string can't be blank"], saved_filter.errors.full_messages
  end

  test 'UIRA-018 two filters may share a name' do
    filter.save!
    filter.save!

    assert_equal 2, SavedFilter.where(name: 'Admins').count
  end

  test "UIRA-019 a user's filters are destroyed with the user, the shared ones stay" do
    ActiveRecord::Migration.suppress_messages do
      [CreateUserPreferences, CreatePushSubscribers, CreatePushMessages, AddSenderUserIdToPushMessages,
       AddMessageTypeToPushMessages, AddTimeZoneColumnsToPushMessages].each { |migration| migration.new.migrate(:up) }
    end
    bob = create_user('bob@example.com')
    filter(admin_user: bob).save!
    filter.save!

    bob.destroy!

    assert_equal [nil], SavedFilter.pluck(:admin_user_id)
  end
end
