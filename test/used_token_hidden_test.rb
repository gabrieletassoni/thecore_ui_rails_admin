# frozen_string_literal: true

require 'test_helper'

# model_driven_api's UsedToken (JWT bookkeeping) stays out of RailsAdmin. model_driven_api is not a
# dependency of this gem (docs/BEHAVIOUR_INVENTORY.md, Optional integrations): the model is excluded
# by name, so the exclusion holds in a host that loads it and costs nothing in one that does not.
class UsedTokenHiddenTest < ActiveSupport::TestCase
  test 'UsedToken is excluded from RailsAdmin by name, without model_driven_api loaded' do
    assert_not defined?(::UsedToken)
    assert_includes RailsAdmin::Config.excluded_models.map(&:to_s), 'UsedToken'
  end
end
