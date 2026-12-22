# frozen_string_literal: true

require 'test_helper'
require 'open3'

# RailsAdmin's configuration after a development code reload (UIRA-063, UIRA-064, #48). RailsAdmin
# resets it at every reload and loads only the host's config/initializers/rails_admin.rb: this gem
# applies its own again, loads again every action file any ATOM required, and runs the blocks
# registered with ThecoreUiRailsAdmin.configure_rails_admin.
class RailsAdminReloadTest < ActiveSupport::TestCase
  CLEAN_ENV = { 'RAILS_ENV' => 'development', 'JUNIT_REPORT_DIR' => nil, 'RUBYOPT' => nil }.freeze

  PROBE = <<~RUBY
    snapshot = lambda do
      config = RailsAdmin::Config
      {
        authenticate: config.authenticate_with != config::DEFAULT_AUTHENTICATION,
        authorize: config.authorize_with != config::DEFAULT_AUTHORIZE,
        current_user: config.current_user_method != config::DEFAULT_CURRENT_USER,
        app_name: config.main_app_name.is_a?(Proc),
        gravatar: config.show_gravatar,
        label_methods: config.label_methods.map(&:to_s),
        excluded: (%w[UsedToken OtpChallenge SolidQueue::Job] & config.excluded_models.map(&:to_s)),
        actions: %i[root collection member].to_h { |type| [type, config::Actions.all(type).map { |a| a.key.to_s }] }
      }
    end
    before = snapshot.call
    Rails.application.reloader.reload!
    print JSON.generate(before: before, after: snapshot.call)
  RUBY

  def reload_snapshots
    dummy = File.expand_path('dummy', __dir__)
    output, status = Open3.capture2e(CLEAN_ENV, 'bin/rails', 'runner', PROBE, chdir: dummy)
    assert status.success?, output
    JSON.parse(output.lines.last.to_s)
  end

  test 'UIRA-063 the configuration and every ATOM action are back after a code reload' do
    snapshots = reload_snapshots
    before = snapshots['before']

    assert_equal [true, true, true, true, false],
                 before.values_at('authenticate', 'authorize', 'current_user', 'app_name', 'gravatar')
    assert_equal %w[UsedToken OtpChallenge SolidQueue::Job], before['excluded']
    assert_includes before['actions']['root'], 'push_notification_test'
    assert_includes before['actions']['root'], 'other_atom_probe'
    assert_includes before['actions']['member'], 'change_password'
    assert_equal before, snapshots['after']
  end

  test 'UIRA-064 a block given to configure_rails_admin is in effect after boot and after a code reload' do
    snapshots = reload_snapshots

    assert_equal %w[display_name name title other_atom_label], snapshots['before']['label_methods']
    assert_equal %w[display_name name title other_atom_label], snapshots['after']['label_methods']
  end

  test 'UIRA-064 without reloading (test, production) a block given to configure_rails_admin runs once' do
    assert_equal %i[display_name name title other_atom_label], RailsAdmin::Config.label_methods
  end

  test 'UIRA-063 without reloading (test, production) every action is registered once' do
    probes = RailsAdmin::Config::Actions.all(:root).select { |action| action.key == :other_atom_probe }
    assert_equal 1, probes.size
  end

  # The host's rails_admin.rb, which RailsAdmin loads again at every reload, or any code that runs
  # again, may give the same block more than once: the later one replaces the earlier.
  test 'UIRA-064 a block given again from the same place is kept once' do
    script = <<~RUBY
      2.times { ThecoreUiRailsAdmin.configure_rails_admin { |config| config.label_methods << :given_twice } }
      Rails.application.reloader.reload!
      print RailsAdmin::Config.label_methods.count(:given_twice)
    RUBY
    dummy = File.expand_path('dummy', __dir__)

    output, status = Open3.capture2e(CLEAN_ENV, 'bin/rails', 'runner', script, chdir: dummy)

    assert status.success?, output
    assert_equal '1', output.lines.last.to_s.strip
  end
end
