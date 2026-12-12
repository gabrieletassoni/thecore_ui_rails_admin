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
    @ann = create_user('ann@example.com')
    @bob = create_user('bob@example.com')
  end

  def create_user(email)
    User.create!(email: email, password: 'Sup3r$ecret', password_confirmation: 'Sup3r$ecret')
  end

  def run_unique_index_migration
    ActiveRecord::Migration.suppress_messages { AddUniqueIndexToUserPreferences.new.migrate(:up) }
  end

  # A save that got past the uniqueness validation, as two concurrent saves do (insert_all would not
  # do: it skips conflicting rows silently once the unique index exists).
  def save_past_validation(user, name, value, updated_at)
    UserPreference.new(user: user, name: name, value: value, created_at: updated_at, updated_at: updated_at)
                  .save!(validate: false)
  end

  def values_of(user, name)
    UserPreference.where(user: user, name: name).pluck(:value)
  end

  test 'UIRA-002 the migration keeps only the latest row of each user and name' do
    save_past_validation(@ann, 'export_User', ['schema_email'], Time.utc(2026, 1, 1))
    save_past_validation(@ann, 'export_User', ['schema_name'], Time.utc(2026, 3, 1))
    save_past_validation(@ann, 'export_User', ['schema_locale'], Time.utc(2026, 2, 1))
    save_past_validation(@ann, 'export_Role', ['schema_name'], Time.utc(2026, 1, 1))
    save_past_validation(@bob, 'export_User', ['schema_admin'], Time.utc(2026, 1, 1))

    run_unique_index_migration

    assert_equal [['schema_name']], values_of(@ann, 'export_User')
    assert_equal [['schema_name']], values_of(@ann, 'export_Role')
    assert_equal [['schema_admin']], values_of(@bob, 'export_User')
  end

  test 'UIRA-002 on equal updated_at the migration keeps the row saved last' do
    save_past_validation(@ann, 'export_User', ['schema_email'], Time.utc(2026, 1, 1))
    save_past_validation(@ann, 'export_User', ['schema_name'], Time.utc(2026, 1, 1))

    run_unique_index_migration

    assert_equal [['schema_name']], values_of(@ann, 'export_User')
  end

  test 'UIRA-002 after the migration the database refuses a second row for the same user and name' do
    run_unique_index_migration
    save_past_validation(@ann, 'export_User', ['schema_email'], Time.utc(2026, 1, 1))

    assert_raises(ActiveRecord::RecordNotUnique) do
      save_past_validation(@ann, 'export_User', ['schema_name'], Time.utc(2026, 2, 1))
    end
  end

  test 'UIRA-002 after the migration another user may store the same name' do
    run_unique_index_migration
    save_past_validation(@ann, 'export_User', ['schema_email'], Time.utc(2026, 1, 1))
    save_past_validation(@bob, 'export_User', ['schema_name'], Time.utc(2026, 1, 1))

    assert_equal 2, UserPreference.where(name: 'export_User').count
  end

  test 'UIRA-002 the migration runs again without error where the index already exists' do
    run_unique_index_migration
    save_past_validation(@ann, 'export_User', ['schema_email'], Time.utc(2026, 1, 1))

    assert_nothing_raised { run_unique_index_migration }
    assert_equal [['schema_email']], values_of(@ann, 'export_User')
  end
end
