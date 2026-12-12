# frozen_string_literal: true

require 'test_helper'
require_relative '../support/load_filters_requests'

# Saved filters belong to the user who saved them; the ownerless ones from before #30 are shared:
# what the load page lists (UIRA-053) and who deletes what (UIRA-054).
class LoadFiltersTest < ActionDispatch::IntegrationTest
  include LoadFiltersRequests

  test "UIRA-053 the load page lists the user's own filters and the shared ones, not another user's" do
    sign_in @ann

    get rails_admin.load_filters_path(model_name: 'user')

    assert_response :success
    assert_equal %w[Mine Shared], listed_names
    assert_equal %w[Mine Shared], names_with_delete_link
  end

  test 'UIRA-054 a user deletes their own filter' do
    sign_in @bob
    with_access_for_everyone do
      delete_filter(@bobs)

      assert_redirected_to rails_admin.load_filters_path(model_name: 'user')
      assert_response :see_other
      follow_redirect!
    end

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

    assert_response :see_other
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
end
