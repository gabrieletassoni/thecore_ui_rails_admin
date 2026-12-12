# frozen_string_literal: true

require 'test_helper'
require_relative '../support/rails_admin_request_tables'
require_relative '../support/test_users'
require 'minitest/mock'

# Saved filters belong to the user who saved them; the ownerless ones from before #30 are shared:
# what the load page lists (UIRA-053) and who deletes what (UIRA-054).
class LoadFiltersTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers
  include TestUsers

  setup do
    @ann = create_user('ann@example.com', admin: true)
    @bob = create_user('bob@example.com')
    @mine = saved_filter('Mine', @ann)
    @bobs = saved_filter("Bob's", @bob)
    @shared = saved_filter('Shared', nil)
    # The dummy app has no asset pipeline, so the full RailsAdmin layout's `_head` raises: render
    # the inner `rails_admin/content` layout instead (docs/agents/test-infrastructure.md).
    @original_layout = RailsAdmin::MainController._layout
    RailsAdmin::MainController.layout 'rails_admin/content'
  end

  teardown { RailsAdmin::MainController.layout @original_layout }

  def saved_filter(name, owner, model: 'User')
    SavedFilter.create!(abstract_model_name: model, name: name, query_string: 'f[admin][1][v]=true', admin_user: owner)
  end

  # A non-admin reaches RailsAdmin only through a role's permissions (thecore_auth_commons): this
  # stands in for a role granting every action.
  def with_access_for_everyone(&)
    full_access = Class.new do
      include CanCan::Ability

      def initialize(_user) = can(:manage, :all)
    end
    Ability.stub(:new, ->(user) { full_access.new(user) }, &)
  end

  # The filter names the load page lists.
  def listed_names
    css_select('li.list-group-item').map { |item| item.text.strip }
  end

  # The listed filter names that carry a delete link.
  def names_with_delete_link
    with_link = css_select('li.list-group-item').select { |item| item.at_css('a[data-method=delete]') }
    with_link.map { |item| item.text.strip }
  end

  test "UIRA-053 the load page lists the user's own filters and the shared ones, not another user's" do
    sign_in @ann

    get rails_admin.load_filters_path(model_name: 'user')

    assert_response :success
    assert_equal %w[Mine Shared], listed_names
    assert_equal %w[Mine Shared], names_with_delete_link
  end

  def delete_filter(filter)
    delete rails_admin.load_filters_path(model_name: 'user', id_to_delete: filter.id)
  end

  test 'UIRA-054 a user deletes their own filter' do
    sign_in @bob
    with_access_for_everyone { delete_filter(@bobs) }

    assert_response :success
    assert_equal 'Filter deleted!', flash[:success]
    assert_not SavedFilter.exists?(@bobs.id)
    assert_equal %w[Shared], listed_names
  end

  test "UIRA-054 another user's filter is not deleted, not even by an admin" do
    sign_in @ann

    delete_filter(@bobs)

    assert_response :not_found
    assert SavedFilter.exists?(@bobs.id)
  end

  test 'UIRA-054 an admin deletes a shared filter' do
    sign_in @ann

    delete_filter(@shared)

    assert_response :success
    assert_not SavedFilter.exists?(@shared.id)
  end

  test 'UIRA-054 a user who is not an admin does not delete a shared filter' do
    sign_in @bob
    with_access_for_everyone { delete_filter(@shared) }

    assert_response :not_found
    assert SavedFilter.exists?(@shared.id)
  end

  test 'UIRA-054 the delete link shows only on filters the user may delete' do
    sign_in @bob
    with_access_for_everyone { get rails_admin.load_filters_path(model_name: 'user') }

    assert_equal ["Bob's", 'Shared'], listed_names
    assert_equal ["Bob's"], names_with_delete_link
  end

  test 'UIRA-054 an unknown id answers 404 and deletes nothing' do
    sign_in @ann

    delete rails_admin.load_filters_path(model_name: 'user', id_to_delete: 0)

    assert_response :not_found
    assert_equal 3, SavedFilter.count
  end

  test 'UIRA-025 a namespaced model lists its filters and links them to its own list' do
    saved_filter('Main', @ann, model: 'ThecoreSettings::Setting')
    sign_in @ann

    get rails_admin.load_filters_path(model_name: 'thecore_settings~setting')

    assert_response :success
    assert_equal %w[Main], listed_names
    assert_select 'li.list-group-item a[href=?]', '/app/thecore_settings~setting?f[admin][1][v]=true'
  end

  test 'UIRA-026 a GET with id_to_delete deletes nothing and lists' do
    sign_in @ann

    get rails_admin.load_filters_path(model_name: 'user', id_to_delete: @mine.id)

    assert_response :success
    assert SavedFilter.exists?(@mine.id)
    assert_nil flash[:success]
    assert_equal %w[Mine Shared], listed_names
  end

  test "UIRA-026 a DELETE of another model's filter answers 404 and deletes nothing" do
    roles = saved_filter('Roles', @ann, model: 'Role')
    sign_in @ann

    delete_filter(roles)

    assert_response :not_found
    assert SavedFilter.exists?(roles.id)
  end
end
