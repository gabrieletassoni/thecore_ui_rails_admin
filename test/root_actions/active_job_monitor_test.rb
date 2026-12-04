require "test_helper"
require_relative "../support/rails_admin_request_tables"

# active_job_monitor embeds the jobs monitor thecore_background_jobs mounts (Mission Control at
# /jobs, thecore_background_jobs >= 3.1.0), not /sidekiq (thecore_ui_rails_admin#22). With an older
# thecore_background_jobs, which has no monitor_path, it falls back to the relative url root + /jobs.
class ActiveJobMonitorActionTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  setup do
    sign_in User.create!(email: "admin@example.com", password: "Sup3r$ecret", password_confirmation: "Sup3r$ecret", admin: true)
    # No asset pipeline in the dummy app: render the inner layout (docs/agents/test-infrastructure.md).
    @original_layout = RailsAdmin::MainController._layout
    RailsAdmin::MainController.layout "rails_admin/content"
    @original_root = ENV["RAILS_RELATIVE_URL_ROOT"]
    ENV.delete("RAILS_RELATIVE_URL_ROOT")
  end

  teardown do
    RailsAdmin::MainController.layout @original_layout
    ENV["RAILS_RELATIVE_URL_ROOT"] = @original_root
    without_monitor_path
  end

  # Defines ThecoreBackgroundJobs.monitor_path as thecore_background_jobs 3.1.0 does, returning +path+.
  def with_monitor_path(path)
    ThecoreBackgroundJobs.define_singleton_method(:monitor_path) { path }
  end

  def without_monitor_path
    ThecoreBackgroundJobs.singleton_class.send(:remove_method, :monitor_path) if ThecoreBackgroundJobs.singleton_class.method_defined?(:monitor_path, false)
  end

  def open_monitor
    get rails_admin.active_job_monitor_path
    assert_response :success
  end

  test "the monitor embeds the path thecore_background_jobs provides" do
    with_monitor_path("/jobs")

    open_monitor

    assert_select "iframe[src='/jobs']"
    assert_select "iframe[src*='sidekiq']", count: 0
  end

  test "the monitor follows monitor_path when it is not the default" do
    with_monitor_path("/mytask/jobs")

    open_monitor

    assert_select "iframe[src='/mytask/jobs']"
  end

  test "without monitor_path (thecore_background_jobs < 3.1) the monitor embeds /jobs" do
    without_monitor_path

    open_monitor

    assert_select "iframe[src='/jobs']"
  end

  test "without monitor_path the fallback honours RAILS_RELATIVE_URL_ROOT" do
    without_monitor_path
    ENV["RAILS_RELATIVE_URL_ROOT"] = "/mytask/"

    open_monitor

    assert_select "iframe[src='/mytask/jobs']"
  end

  test "the page title says Jobs, not Sidekiq" do
    with_monitor_path("/jobs")

    open_monitor

    assert_select "iframe[title='Jobs monitor']"
    assert_no_match(/sidekiq/i, response.body)
  end

  test "the action is labelled Jobs, in English and Italian" do
    assert_equal "Jobs", I18n.t("admin.actions.active_job_monitor.menu", locale: :en)
    assert_equal "Jobs", I18n.t("admin.actions.active_job_monitor.title", locale: :en)
    assert_equal "Jobs", I18n.t("admin.actions.active_job_monitor.breadcrumb", locale: :en)
    assert_equal "Job", I18n.t("admin.actions.active_job_monitor.menu", locale: :it)
    assert_equal "Job", I18n.t("admin.actions.active_job_monitor.title", locale: :it)
    assert_equal "Job", I18n.t("admin.actions.active_job_monitor.breadcrumb", locale: :it)
  end
end
