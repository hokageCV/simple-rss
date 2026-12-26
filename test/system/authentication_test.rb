require "application_system_test_case"

class AuthenticationTest < ApplicationSystemTestCase
  include ActionMailer::TestHelper

  test "expanding the sidebar persists across navigation and logout ends the session" do
    sign_in_as
    click_button "Collapse sidebar"
    assert_selector "aside[data-collapsed='true']"
    click_button "Collapse sidebar"
    click_link "Feeds"
    assert_current_path feeds_path
    assert_selector "aside[data-collapsed='false']"
    click_button "Logout"
    assert_current_path new_session_path
    assert_signed_out
  end

  test "resetting a password via email invalidates the reset link" do
    visit new_session_path
    click_link "Forgot password?"
    fill_in "email_address", with: users(:one).email_address
    mail = capture_emails do
      click_button "Email reset instructions"
      assert_current_path new_session_path
    end.sole
    assert_equal [ users(:one).email_address ], mail.to
    link = Nokogiri::HTML((mail.html_part || mail).body.decoded).at_css("a")["href"]
    path = URI(link).request_uri
    visit path
    fill_in "password", with: "updated-password"
    fill_in "password_confirmation", with: "updated-password"
    click_button "Save"
    assert_current_path new_session_path
    visit path
    assert_text "Password reset link is invalid or has expired."
    sign_in_with("updated-password")
    assert_signed_in_as(users(:one).email_address)
  end

  test "recovery gives the same feedback for known and unknown email addresses" do
    feedback = [ users(:one).email_address, "unknown@example.com" ].map do |email|
      visit new_password_path
      assert_selector "#email_address[autocomplete='email']"
      fill_in "email_address", with: email
      click_button "Email reset instructions"
      assert_current_path new_session_path
      find("[role='status']").text
    end

    assert_equal [ "If an account matches that email address, you’ll receive password reset instructions." ], feedback.uniq
  end

  test "invalid recovery passwords show field errors without consuming the reset link" do
    user = users(:one)
    visit edit_password_path(user.password_reset_token)
    page.execute_script("arguments[0].form.noValidate = true", find_button("Save"))
    click_button "Save"

    assert_selector "#password[aria-invalid='true'][aria-describedby~='password_error']"
    assert_selector "#password_error", text: "Password can't be blank"
    assert user.reload.authenticate("password")

    fill_in "password", with: "updated-password"
    fill_in "password_confirmation", with: "different-password"
    click_button "Save"

    assert_selector "#password_confirmation[aria-invalid='true'][aria-describedby='password_confirmation_error']"
    assert_selector "#password_confirmation_error", text: "doesn't match"
    assert_field "password", with: ""
    assert_field "password_confirmation", with: ""

    fill_in "password", with: "updated-password"
    fill_in "password_confirmation", with: "updated-password"
    click_button "Save"
    assert_selector "[role='status']", text: "Password has been reset."
  end

  test "signing up starts a session" do
    register("reader@example.com")
    assert_signed_in_as("reader@example.com")
  end

  test "an existing email cannot be registered again" do
    register(users(:one).email_address)
    assert_selector "#user_email_address[aria-invalid='true'][aria-describedby='user_email_address_error']"
    assert_selector "#user_email_address_error", text: "Email address has already been taken"
    assert_field "user_email_address", with: users(:one).email_address
    assert_field "user_password", with: ""
    assert_signed_out
  end

  test "registration describes password requirements and reports short passwords inline" do
    visit new_registration_path
    assert_selector "#user_name[autocomplete='name']"
    assert_selector "#user_password[minlength='8'][autocomplete='new-password'][aria-describedby='user_password_hint']"
    assert_selector "#user_password_hint", text: "Use at least 8 characters."
    fill_in "user_name", with: "Reader"
    fill_in "user_email_address", with: "reader@example.com"
    fill_in "user_password", with: "short"
    fill_in "user_password_confirmation", with: "short"
    page.execute_script("arguments[0].form.noValidate = true", find_button("Register"))
    click_button "Register"

    assert_selector "#user_password[aria-invalid='true'][aria-describedby='user_password_hint user_password_error']"
    assert_selector "#user_password_error", text: "minimum is 8 characters"
    assert_field "user_password", with: ""
  end

  test "authentication forms fit mobile and desktop and password visibility works by keyboard" do
    browser = page.driver.browser
    routes = [ new_session_path, new_registration_path, new_password_path, edit_password_path(users(:one).password_reset_token) ]

    [ 375, 1280 ].each do |width|
      browser.execute_cdp("Emulation.setDeviceMetricsOverride", width: width, height: 850, deviceScaleFactor: 1, mobile: false)
      routes.each do |path|
        visit path
        assert_selector "main h1"
        assert_equal 0, page.evaluate_script(
          "document.documentElement.scrollWidth - document.documentElement.clientWidth"
        ), "#{path} overflows at #{width}px"
      end

      fill_in "password", with: "updated-password"
      find_button("Show new password").send_keys(:enter)
      assert_selector "#password[type='text'][autocomplete='new-password']"
      assert_selector "#password_confirmation[type='password']"
      assert_selector "button[aria-controls='password']:focus", text: "Hide"
      find_button("Hide new password").send_keys(:space)
      assert_selector "#password[type='password']"
      assert_field "password", with: "updated-password"
    end
  ensure
    browser.execute_cdp("Emulation.clearDeviceMetricsOverride")
  end

  test "signing in starts a session" do
    sign_in_with("password")
    assert_signed_in_as(users(:one).email_address)
  end

  test "a revealed password is cleared when returning to sign in" do
    visit new_session_path
    assert_selector "#password[autocomplete='current-password']"
    fill_in "password", with: "example-password"
    click_button "Show password"
    assert_field "password", with: "example-password", type: "text"
    click_link "Create account"
    assert_current_path new_registration_path

    page.go_back
    assert_selector "#password[type='password']"
    assert_field "password", with: ""
    assert_button "Show password"
  end

  test "an incorrect password leaves the visitor signed out" do
    sign_in_with("wrong-password")
    assert_text "Try another email address or password."
    assert_signed_out
  end

  private
    def register(email)
      visit new_registration_path
      fill_in "user_name", with: "Reader"
      fill_in "user_email_address", with: email
      fill_in "user_password", with: "reader-password"
      fill_in "user_password_confirmation", with: "reader-password"
      click_button "Register"
    end

    def sign_in_with(password)
      visit new_session_path
      fill_in "email_address", with: users(:one).email_address
      fill_in "password", with: password
      click_button "Sign in"
    end

    def assert_signed_in_as(email)
      assert_current_path root_path
      page.refresh
      assert_text "Recent Articles"
      user = User.find_by!(email_address: email)
      assert_link href: profile_user_path(user), visible: :all
    end

    def assert_signed_out
      visit root_path
      assert_current_path new_session_path
    end
end
