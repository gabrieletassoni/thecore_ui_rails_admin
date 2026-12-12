# frozen_string_literal: true

require 'test_helper'
require_relative '../support/rails_admin_request_tables'
require_relative '../support/test_users'
require 'minitest/mock'

# Saved filters belong to the user who saved them; the ownerless ones from before #30 are shared
# (UIRA-019).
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

  def saved_filter(name, owner)
    SavedFilter.create!(abstract_model_name: 'User', name: name, query_string: 'f[admin][1][v]=true',
                        admin_user: owner)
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

  test "UIRA-019 the load page lists the user's own filters and the shared ones, not another user's" do
    sign_in @ann

    get rails_admin.load_filters_path(model_name: 'user')

    assert_response :success
    assert_equal %w[Mine Shared], listed_names
  end

  def delete_filter(filter)
    delete rails_admin.load_filters_path(model_name: 'user', id_to_delete: filter.id)
  end

  test 'UIRA-019 a user deletes their own filter' do
    sign_in @bob
    with_access_for_everyone { delete_filter(@bobs) }

    assert_response :success
    assert_equal 'Filter deleted!', flash[:success]
    assert_not SavedFilter.exists?(@bobs.id)
    assert_equal %w[Shared], listed_names
  end

  test "UIRA-019 another user's filter is not deleted, not even by an admin" do
    sign_in @ann

    delete_filter(@bobs)

    assert_response :not_found
    assert SavedFilter.exists?(@bobs.id)
  end

  test 'UIRA-019 an admin deletes a shared filter' do
    sign_in @ann

    delete_filter(@shared)

    assert_response :success
    assert_not SavedFilter.exists?(@shared.id)
  end

  test 'UIRA-019 a user who is not an admin does not delete a shared filter' do
    sign_in @bob
    with_access_for_everyone { delete_filter(@shared) }

    assert_response :not_found
    assert SavedFilter.exists?(@shared.id)
  end

  test 'UIRA-019 the delete link shows only on filters the user may delete' do
    sign_in @bob
    with_access_for_everyone { get rails_admin.load_filters_path(model_name: 'user') }

    assert_equal ["Bob's", 'Shared'], listed_names
    with_delete_link = css_select('li.list-group-item').select { |item| item.at_css('a[data-method=delete]') }
    assert_equal ["Bob's"], with_delete_link.map(&:text).map(&:strip)
  end
end
