# frozen_string_literal: true

require 'test_helper'

# The RailsAdmin page script has no JS runner in the Dummy app, so UIRA-048 is checked on its source.
class UiJsTest < ActiveSupport::TestCase
  UI_JS = ThecoreUiRailsAdmin::Engine.root.join('app/assets/javascripts/rails_admin/custom/ui.js.erb').read

  test 'UIRA-048 the page script writes nothing to the console log' do
    assert_empty UI_JS.lines.grep(/console\.(?:log|debug|info)\b/)
  end

  test 'UIRA-048 the page script still asks before Export all and keeps the list query on Save filters' do
    assert_includes UI_JS, "confirm('<%=I18n.t :are_you_sure %>')"
    assert_includes UI_JS, 'link.href = link.href.split(\'?\')[0] + currentQuery'
  end
end
