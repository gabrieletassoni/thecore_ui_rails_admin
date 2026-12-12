# frozen_string_literal: true

require 'test_helper'
require_relative 'support/rails_admin_request_tables'

# SavedFilter model seam (docs/BEHAVIOUR_INVENTORY.md): a filter needs a model, a name and a query.
class SavedFilterTest < ActiveSupport::TestCase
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

    assert filter(abstract_model_name: 'Role').valid?
    assert filter.valid?
  end
end
