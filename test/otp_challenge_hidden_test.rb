# frozen_string_literal: true

require 'test_helper'

# thecore_auth_commons' OtpChallenge rows are the OTP flow's internal state: out of RailsAdmin
# (UIRA-056, #40), by name, like the Solid tables and UsedToken.
class OtpChallengeHiddenTest < ActiveSupport::TestCase
  test 'UIRA-056 OtpChallenge is excluded from RailsAdmin' do
    assert_includes RailsAdmin::Config.excluded_models.map(&:to_s), 'OtpChallenge'
    assert_not_includes RailsAdmin::Config.models.filter_map { |m| m.abstract_model&.model_name }, 'OtpChallenge'
  end
end
