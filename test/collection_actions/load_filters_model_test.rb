# frozen_string_literal: true

require 'test_helper'
require_relative '../support/load_filters_requests'

# load_filters works on the current model only, namespaced ones included, and deletes only on a
# DELETE (UIRA-025, UIRA-026, #32).
class LoadFiltersModelTest < ActionDispatch::IntegrationTest
  include LoadFiltersRequests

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

    delete_filter(roles, model: 'user')

    assert_response :not_found
    assert SavedFilter.exists?(roles.id)
  end

  test 'UIRA-025 a filter links to its model list and, if deletable, to its delete' do
    sign_in @ann

    get rails_admin.load_filters_path(model_name: 'user')

    assert_select 'li.list-group-item a[href=?]', '/app/user?f[admin][1][v]=true', count: 2
    assert_select 'li.list-group-item a[href=?]', "/app/user/load_filters?id_to_delete=#{@mine.id}"
  end
end
