# frozen_string_literal: true

# The general_computation results of the signed-in user, and only theirs (UIRA-050, #39).
# Frontend: consumer.subscriptions.create({ channel: "GeneralComputationChannel" }, { received(data) {} })
# receives { topic: "general_computation", status:, message: }. The host's
# ApplicationCable::Connection identifies current_user (thecore_backend_commons' CableConnectionConcern).
class GeneralComputationChannel < ApplicationCable::Channel
  def subscribed
    stream_for current_user
  end
end
