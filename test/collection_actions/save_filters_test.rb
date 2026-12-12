require "test_helper"
require_relative "../support/rails_admin_request_tables"

# save_filters reads the filters to save from the Referer's query string. Without a Referer, or
# with one that carries no filters, it goes back to the list with a notice instead of a 500
# (MyApp private ticket 6256).
class SaveFiltersTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  NOTHING_TO_SAVE = "There are no filters to save: apply some filters to the list first."
  FILTERS = "f%5Bemail%5D%5B1%5D%5Bo%5D=like&f%5Bemail%5D%5B1%5D%5Bv%5D=admin"

  setup do
    @admin = User.create!(email: "admin@example.com", password: "Sup3r$ecret", password_confirmation: "Sup3r$ecret", admin: true)
    sign_in @admin
    # The dummy app has no asset pipeline, so the full RailsAdmin layout's `_head` raises: render
    # the inner `rails_admin/content` layout instead (docs/agents/test-infrastructure.md).
    @original_layout = RailsAdmin::MainController._layout
    RailsAdmin::MainController.layout "rails_admin/content"
  end

  teardown { RailsAdmin::MainController.layout @original_layout }

  # The user list's URL with +query+, as the browser sends it in the Referer.
  def list_url(query = nil)
    [rails_admin.index_url(model_name: "user"), query].compact.join("?")
  end

  # The preview of save_filters, as the admin's page shows it.
  def preview_for(query)
    get rails_admin.save_filters_path(model_name: "user"), headers: { "Referer" => list_url(query) }
    assert_response :success
    css_select("label[for=filter_query] + div").first.inner_html.strip
  end

  test "opening save_filters without a Referer goes back to the list with a notice" do
    get rails_admin.save_filters_path(model_name: "user")

    assert_redirected_to rails_admin.index_path(model_name: "user")
    assert_equal NOTHING_TO_SAVE, flash[:notice]
  end

  test "saving without a Referer creates no filter and goes back to the list with a notice" do
    post rails_admin.save_filters_path(model_name: "user"), params: { filter_name: "Admins" }

    assert_redirected_to rails_admin.index_path(model_name: "user")
    assert_equal NOTHING_TO_SAVE, flash[:notice]
    assert_equal 0, SavedFilter.count
  end

  test "opening save_filters from a list with no filters goes back to the list with a notice" do
    get rails_admin.save_filters_path(model_name: "user"), headers: { "Referer" => list_url }

    assert_redirected_to rails_admin.index_path(model_name: "user")
    assert_equal NOTHING_TO_SAVE, flash[:notice]
  end

  test "opening save_filters from a filtered list shows the form" do
    get rails_admin.save_filters_path(model_name: "user"), headers: { "Referer" => list_url(FILTERS) }

    assert_response :success
    assert_select "input[name=filter_name]"
    assert_select "input[name=query_string][value=?]", FILTERS
  end

  test "saving from a filtered list stores that list's filters" do
    post rails_admin.save_filters_path(model_name: "user"), params: { filter_name: "Admins" },
                                                            headers: { "Referer" => list_url(FILTERS) }

    assert_redirected_to rails_admin.index_path(model_name: "user")
    saved = SavedFilter.sole
    assert_equal "Admins", saved.name
    assert_equal "User", saved.abstract_model_name
    assert_equal FILTERS, saved.query_string
  end

  test "a malformed Referer goes back to the list with a notice" do
    get rails_admin.save_filters_path(model_name: "user"), headers: { "Referer" => "http://exa mple.com/?#{FILTERS}" }

    assert_redirected_to rails_admin.index_path(model_name: "user")
    assert_equal NOTHING_TO_SAVE, flash[:notice]
  end

  test "UIRA-023 HTML in a filter value is shown as text, never as markup" do
    preview = preview_for("f[email][1][o]=is&f[email][1][v]=#{CGI.escape("<img src=x onerror=alert(1)>")}")

    assert_equal "Email Is &lt;img src=x onerror=alert(1)&gt;", preview
    assert_select "img[onerror]", false
  end

  test "UIRA-023 HTML in a field name or an operator is shown as text too" do
    field = CGI.escape("<b>x</b>")
    preview = preview_for("f[#{field}][1][o]=#{CGI.escape("<i>op</i>")}&f[#{field}][1][v]=1")

    assert_equal "&lt;b&gt;x&lt;/b&gt; &lt;i&gt;op&lt;/i&gt; 1", preview
  end

  test "UIRA-022 ordinary filters keep their readable preview, one condition per line" do
    preview = preview_for("#{FILTERS}&f[admin][2][o]=_discard&f[admin][2][v]=true")

    assert_equal "Email Like admin<br>Administrator? Discard Yes", preview
  end

  test "UIRA-022 arrays are joined, false reads No, and blank conditions are skipped" do
    preview = preview_for("f[email][1][o]=like&f[email][1][v][]=a&f[email][1][v][]=b" \
                          "&f[admin][2][o]=_discard&f[admin][2][v]=false&f[locale][3][o]=is&f[locale][3][v]=")

    assert_equal "Email Like a, b<br>Administrator? Discard No", preview
  end

  test "UIRA-022 a list query without filters previews No filters to be saved" do
    assert_equal "<p>No filters to be saved</p>", preview_for("sort=email")
  end

  test "UIRA-019 a saved filter belongs to the user who saved it" do
    post rails_admin.save_filters_path(model_name: "user"), params: { filter_name: "Admins" },
                                                            headers: { "Referer" => list_url(FILTERS) }

    assert_equal @admin, SavedFilter.sole.admin_user
  end
end
