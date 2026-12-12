# frozen_string_literal: true

require 'test_helper'
require_relative 'support/rails_admin_request_tables'
require_relative 'support/test_users'

# Settings and Actions are list-and-edit only (UIRA-033), for admins and for role users alike: the
# rules are FinalAbilities, so no database role permission lifts them (#36).
class AbilitiesTest < ActiveSupport::TestCase
  include TestUsers

  SETTING_ALLOWED = %i[index edit].freeze
  SETTING_DENIED = %i[create destroy show].freeze
  ACTION_ALLOWED = %i[index].freeze
  ACTION_DENIED = %i[edit update show destroy create].freeze

  test 'UIRA-033 an admin lists and edits Settings and lists Actions, nothing more' do
    assert_list_and_edit_only Ability.new(create_user('admin@example.com', admin: true))
  end

  test 'UIRA-033 a role permission to manage all does not lift the rules' do
    user = create_user('planner@example.com')
    user.roles << role_with_permission('can', 'manage', 'all')

    ability = Ability.new(user)

    assert_list_and_edit_only ability
    assert ability.can?(:destroy, User)
  end

  private

  def assert_list_and_edit_only(ability)
    SETTING_ALLOWED.each { |action| assert ability.can?(action, ThecoreSettings::Setting), "#{action} Setting" }
    SETTING_DENIED.each { |action| assert ability.cannot?(action, ThecoreSettings::Setting), "#{action} Setting" }
    ACTION_ALLOWED.each { |action| assert ability.can?(action, Action), "#{action} Action" }
    assert ability.can?(:access, :rails_admin)
    ACTION_DENIED.each { |action| assert ability.cannot?(action, Action), "#{action} Action" }
  end

  def role_with_permission(predicate, action, target)
    Role.create!(name: 'everything').tap do |role|
      role.permissions << Permission.create!(
        predicate: Predicate.find_or_create_by!(name: predicate),
        action: Action.find_or_create_by!(name: action),
        target: Target.find_or_create_by!(name: target)
      )
    end
  end
end
