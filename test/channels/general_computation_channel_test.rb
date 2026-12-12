# frozen_string_literal: true

require 'test_helper'
require_relative '../support/rails_admin_request_tables'

# A subscriber hears only their own general_computation results (UIRA-050, #39).
class GeneralComputationChannelTest < ActionCable::Channel::TestCase
  def create_user(email)
    User.create!(email: email, password: 'Sup3r$ecret', password_confirmation: 'Sup3r$ecret')
  end

  test "UIRA-050 a subscription streams the connected user's results, not another user's" do
    ann = create_user('ann@example.com')
    bob = create_user('bob@example.com')
    stub_connection current_user: ann

    subscribe

    assert subscription.confirmed?
    assert_equal [GeneralComputationChannel.broadcasting_for(ann)], subscription.streams
    assert_not_equal GeneralComputationChannel.broadcasting_for(ann), GeneralComputationChannel.broadcasting_for(bob)
  end
end
