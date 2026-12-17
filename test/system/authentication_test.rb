require "application_system_test_case"

class AuthenticationTest < ApplicationSystemTestCase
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
