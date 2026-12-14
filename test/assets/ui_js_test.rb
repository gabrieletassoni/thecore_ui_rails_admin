# frozen_string_literal: true

require 'test_helper'

# The Dummy app has no asset pipeline and no JS runner, so UIRA-048 is checked on the template source.
class UiJsTest < ActiveSupport::TestCase
  UI_JS_ERB_SOURCE = ThecoreUiRailsAdmin::Engine.root.join('app/assets/javascripts/rails_admin/custom/ui.js.erb').read

  test 'UIRA-048 the page script calls the console only for a failed export-defaults save' do
    assert_equal ["console.error('Error:', error);"], UI_JS_ERB_SOURCE.lines.grep(/console\./).map(&:strip)
  end

  test 'UIRA-048 the page script keeps its helpers' do
    [
      "document.currentUserId = document.querySelector('meta[name=\"current-user-id\"]')",
      "document.currentModelName = currentURL.pathname.split('/')[2]",
      "asset_path('app_logo.svg')",
      "link.href = link.href.split('?')[0] + currentQuery",
      "confirm('<%=I18n.t :are_you_sure %>')",
      "fetch('/app/general_computation'"
    ].each { |line| assert_includes UI_JS_ERB_SOURCE, line }
  end

  test 'UIRA-013 the jobs monitor frame follows its page after a Turbo tab change' do
    adjust = UI_JS_ERB_SOURCE[/const adjustIframe = function.*?\n};/m]

    assert adjust, 'adjustIframe is defined'
    assert_includes adjust, 'new win.ResizeObserver(fit)'
    assert_includes adjust, "doc.addEventListener('turbo:load', watch)"
  end
end
