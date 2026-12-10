require "test_helper"

# GitHub issue #24: Solid Queue and Solid Cable tables are internals of the job
# queue and of Action Cable. RailsAdmin must not list them: the jobs are watched
# from the Jobs root action (Mission Control at /jobs, #22).
class SolidModelsHiddenTest < ActiveSupport::TestCase
  SOLID_MODELS = %w[
    SolidQueue::Job SolidQueue::ReadyExecution SolidQueue::ClaimedExecution
    SolidQueue::BlockedExecution SolidQueue::ScheduledExecution SolidQueue::FailedExecution
    SolidQueue::RecurringTask SolidQueue::RecurringExecution SolidQueue::Process
    SolidQueue::Pause SolidQueue::Semaphore SolidCable::Message
  ].freeze

  test "every Solid Queue and Solid Cable model is excluded from RailsAdmin" do
    excluded = RailsAdmin::Config.excluded_models.map(&:to_s)

    SOLID_MODELS.each { |name| assert_includes excluded, name }
  end

  test "RailsAdmin lists no Solid Queue or Solid Cable model" do
    assert_empty RailsAdmin::Config.models_pool.grep(/\ASolid(Queue|Cable)::/)
  end

  test "the other models stay listed" do
    assert_includes RailsAdmin::Config.models_pool, "User"
  end
end
