# frozen_string_literal: true

# For tests that create the push tables inside their transaction. RailsAdmin::AbstractModel.all and the
# schema cache keep what they saw at the first call: after the rollback they would still list
# PushSubscriber and PushMessage, whose tables are gone, and a later test that reads RailsAdmin's
# configuration would fail, depending on the order.
module PushTablesReset
  def after_teardown
    super # rolls the tables back
    [PushSubscriber, PushMessage].each(&:reset_column_information)
    RailsAdmin::AbstractModel.reset
  end
end
