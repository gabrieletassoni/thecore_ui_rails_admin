# frozen_string_literal: true

require 'test_helper'
require_relative '../support/general_computation_requests'

# Saving export defaults: no field selected clears them, a failed save answers 422 and a malformed
# request 400, never 500 (UIRA-009, #27).
class GeneralComputationUpsertTest < ActionDispatch::IntegrationTest
  include GeneralComputationRequests

  test 'UIRA-009 saving no fields deletes the preference and answers 200' do
    UserPreference.create!(user: @ann, name: 'export_User', value: ['schema_email'])
    UserPreference.create!(user: @bob, name: 'export_User', value: ['schema_admin'])

    post_upsert({ name: 'export_User' }, { value: [] })

    assert_response :ok
    assert_equal({ 'message' => 'User preference saved' }, response.parsed_body)
    assert_empty values_of(@ann)
    assert_equal [['schema_admin']], values_of(@bob)
  end

  test 'UIRA-009 saving no fields when there is no preference answers 200' do
    post_upsert({ name: 'export_User' }, { value: [] })

    assert_response :ok
    assert_equal({ 'message' => 'User preference saved' }, response.parsed_body)
    assert_equal 0, UserPreference.count
  end

  {
    'a value that is not a list' => [{ name: 'export_User' }, { value: 'schema_email' }, "Value can't be blank"],
    'a list holding an object' => [{ name: 'export_User' }, { value: [{ id: 1 }] }, "Value can't be blank"],
    'no fields' => [{ name: 'export_User' }, nil, "Value can't be blank"],
    'no name' => [{}, { value: ['schema_email'] }, "Name can't be blank"]
  }.each do |what, (finders, fields, error)|
    test "UIRA-009 an upsert with #{what} answers 422 with the validation messages" do
      post_upsert(finders, fields)

      assert_response :unprocessable_entity
      assert_includes response.parsed_body['message'], "Error saving user preference: #{error}"
      assert_equal 0, UserPreference.count
    end
  end

  test 'UIRA-009 fields that are not an object answer 400' do
    post_upsert({ name: 'export_User' }, 'schema_email')

    assert_response :bad_request
    assert_equal({ 'message' => 'Malformed request' }, response.parsed_body)
    assert_equal 0, UserPreference.count
  end

  test 'UIRA-009 finders that are not an object answer 400' do
    post_upsert('export_User', { value: ['schema_email'] })

    assert_response :bad_request
    assert_equal({ 'message' => 'Malformed request' }, response.parsed_body)
    assert_equal 0, UserPreference.count
  end
end
