# frozen_string_literal: true

require 'test_helper'
require_relative 'support/rails_admin_request_tables'

# UserPreference model seam (docs/BEHAVIOUR_INVENTORY.md). The Dummy app has no user_preferences
# table: each test builds it with the gem's own migrations, inside the test's transaction (PostgreSQL
# DDL is transactional), so nothing outlives the test.
Dir[File.expand_path('../db/migrate/*user_preferences*.rb', __dir__)].each { |file| require file }

class UserPreferenceTest < ActiveSupport::TestCase
  setup do
    ActiveRecord::Migration.suppress_messages { CreateUserPreferences.new.migrate(:up) }
    UserPreference.reset_column_information
    @ann = User.create!(email: 'ann@example.com', password: 'Sup3r$ecret', password_confirmation: 'Sup3r$ecret')
    @bob = User.create!(email: 'bob@example.com', password: 'Sup3r$ecret', password_confirmation: 'Sup3r$ecret')
  end

  def add_unique_index
    ActiveRecord::Migration.suppress_messages { AddUniqueIndexToUserPreferences.new.migrate(:up) }
  end

  # A save that got past the uniqueness validation, as two concurrent saves do (insert_all would not
  # do: it skips conflicting rows silently once the unique index exists).
  def insert(user, name, value, updated_at)
    UserPreference.new(user: user, name: name, value: value, created_at: updated_at, updated_at: updated_at)
                  .save!(validate: false)
  end

  test 'UIRA-002 the migration keeps only the latest row of each user and name' do
    insert(@ann, 'export_User', ['schema_email'], Time.utc(2026, 1, 1))
    insert(@ann, 'export_User', ['schema_name'], Time.utc(2026, 3, 1))
    insert(@ann, 'export_User', ['schema_locale'], Time.utc(2026, 2, 1))
    insert(@ann, 'export_Role', ['schema_name'], Time.utc(2026, 1, 1))
    insert(@bob, 'export_User', ['schema_admin'], Time.utc(2026, 1, 1))

    add_unique_index

    assert_equal [['schema_name']], UserPreference.where(user: @ann, name: 'export_User').pluck(:value)
    assert_equal [['schema_name']], UserPreference.where(user: @ann, name: 'export_Role').pluck(:value)
    assert_equal [['schema_admin']], UserPreference.where(user: @bob, name: 'export_User').pluck(:value)
  end

  test 'UIRA-002 after the migration the database refuses a second row for the same user and name' do
    add_unique_index
    insert(@ann, 'export_User', ['schema_email'], Time.utc(2026, 1, 1))

    assert_raises(ActiveRecord::RecordNotUnique) { insert(@ann, 'export_User', ['schema_name'], Time.utc(2026, 2, 1)) }
  end

  test 'UIRA-002 after the migration another user may store the same name' do
    add_unique_index
    insert(@ann, 'export_User', ['schema_email'], Time.utc(2026, 1, 1))
    insert(@bob, 'export_User', ['schema_name'], Time.utc(2026, 1, 1))

    assert_equal 2, UserPreference.where(name: 'export_User').count
  end

  test 'UIRA-002 the migration runs again without error where the index already exists' do
    add_unique_index
    insert(@ann, 'export_User', ['schema_email'], Time.utc(2026, 1, 1))

    assert_nothing_raised { add_unique_index }
    assert_equal [['schema_email']], UserPreference.where(user: @ann, name: 'export_User').pluck(:value)
  end
end
