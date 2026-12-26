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

  test "signing up starts a session" do
    register("reader@example.com")
    assert_signed_in_as("reader@example.com")
  end

  test "an existing email cannot be registered again" do
    register(users(:one).email_address)
    assert_text "This email is already taken."
    assert_signed_out
  end

  test "signing in starts a session" do
    sign_in_with("password")
    assert_signed_in_as(users(:one).email_address)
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
