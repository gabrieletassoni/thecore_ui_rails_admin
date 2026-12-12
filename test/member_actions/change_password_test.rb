require "test_helper"

require_relative "../support/rails_admin_request_tables"

class ChangePasswordActionTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  setup do
    @user = User.create!(email: "admin@example.com", password: "Sup3r$ecret", password_confirmation: "Sup3r$ecret", admin: true)
    sign_in @user

    # The dummy app has no working asset pipeline (see thecore_ui_rails_admin's
    # docs/agents/test-infrastructure.md: sprockets/propshaft/importmap-rails are all absent from
    # this gem's bundle), so `layouts/rails_admin/application`'s `_head`
    # partial blows up on the asset tags regardless of `asset_source`.
    # `layouts/rails_admin/content` is the inner layout application.html.erb
    # itself renders -- it carries the flash box (what "evidenziando
    # l'errore come fa rails_admin" means here) without needing `_head`.
    @original_layout = RailsAdmin::MainController._layout
    RailsAdmin::MainController.layout "rails_admin/content"
  end

  teardown do
    RailsAdmin::MainController.layout @original_layout
  end

  test "GET change_password shows the password requirements disclaimer with the configured minimum length" do
    get rails_admin.change_password_path(model_name: "user", id: @user.id)

    assert_response :success
    assert_select ".alert-info", text: I18n.t("admin.actions.change_password.requirements", min_length: User.password_length.min)
  end

  test "PATCH with mismatched confirmation does not redirect, and re-renders the form highlighting the error" do
    patch rails_admin.change_password_path(model_name: "user", id: @user.id),
          params: { user: { password: "Vali3d$Pass", password_confirmation: "Different1$" } }

    assert_response :not_acceptable
    assert_select "div.alert-danger"
    assert_select "div.has-error"
    assert_select ".help-inline.text-danger"
  end

  test "PATCH failure does not repeat a field's specific error text in both the flash banner and inline" do
    patch rails_admin.change_password_path(model_name: "user", id: @user.id),
          params: { user: { password: "Vali3d$Pass", password_confirmation: "Different1$" } }

    assert_response :not_acceptable
    flash_banner = css_select("div.alert-danger").first.text
    inline_error = css_select(".help-inline.text-danger").first.text

    assert_includes inline_error, "match Password"
    refute_includes flash_banner, "match Password"
  end

  test "PATCH failure never re-populates the password fields with the submitted values" do
    patch rails_admin.change_password_path(model_name: "user", id: @user.id),
          params: { user: { password: "Vali3d$Pass", password_confirmation: "Different1$" } }

    assert_response :not_acceptable
    refute_includes response.body, "Vali3d$Pass"
    refute_includes response.body, "Different1$"
  end

  test "PATCH with a valid, matching password succeeds and redirects away from the change_password page" do
    patch rails_admin.change_password_path(model_name: "user", id: @user.id),
          params: { user: { password: "Vali3d$Pass", password_confirmation: "Vali3d$Pass" } }

    assert_response :redirect
    refute_includes response.location, "change_password"
    assert @user.reload.valid_password?("Vali3d$Pass")
  end

  test "UIRA-029 an admin who changes their own password stays signed in" do
    patch rails_admin.change_password_path(model_name: "user", id: @user.id),
          params: { user: { password: "Own$ecret9X", password_confirmation: "Own$ecret9X" } }
    assert_redirected_to rails_admin.index_path(model_name: "user")

    # A page that renders in the Dummy app (its User list and dashboard do not): only a signed-in admin gets it.
    get rails_admin.change_password_path(model_name: "user", id: @user.id)

    assert_response :success
    assert @user.reload.valid_password?("Own$ecret9X")
  end

  test "UIRA-029 an admin who changes another user's password stays signed in as themselves" do
    bob = User.create!(email: "bob@example.com", password: "Sup3r$ecret", password_confirmation: "Sup3r$ecret")

    patch rails_admin.change_password_path(model_name: "user", id: bob.id),
          params: { user: { password: "Bob$ecret9X", password_confirmation: "Bob$ecret9X" } }
    get rails_admin.change_password_path(model_name: "user", id: @user.id)

    assert_response :success
    assert_equal @user, controller.current_user
    assert bob.reload.valid_password?("Bob$ecret9X")
  end

  {
    "no user parameter" => nil,
    "a user parameter that is not an object" => "foo",
    "no password in the user parameter" => { password_confirmation: "Abcdefgh1$" },
    "a password that is a list" => { password: ["Abcdefgh1$"], password_confirmation: ["Abcdefgh1$"] }
  }.each do |what, user|
    test "UIRA-055 a PATCH with #{what} re-renders the form, password unchanged" do
      patch rails_admin.change_password_path(model_name: "user", id: @user.id), params: { user: user }.compact

      assert_response :not_acceptable
      assert_select "div.alert-danger", text: /Warning! Please correct the highlighted field\(s\) below\./
      assert_select "input[type=password]", 2
      assert @user.reload.valid_password?("Sup3r$ecret")
    end
  end
end
