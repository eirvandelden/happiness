require "application_system_test_case"

# Proves Capybara's browser reset keeps system tests isolated from each other.
class BrowserResetTest < ApplicationSystemTestCase
  test "reset signs the user out" do
    system_sign_in_as(users(:user))

    Capybara.reset_sessions!
    visit edit_preferences_path

    assert_current_path new_session_path
  end

  test "reset clears local storage" do
    visit new_session_path
    execute_script("localStorage.setItem('probe', '1')")

    Capybara.reset_sessions!
    visit new_session_path

    assert_nil evaluate_script("localStorage.getItem('probe')")
  end

  test "reset with a dialog open still signs the user out" do
    system_sign_in_as(users(:user))
    execute_script("setTimeout(() => confirm('probe'), 0)")
    wait_for_dialog

    Capybara.reset_sessions!
    visit edit_preferences_path

    assert_current_path new_session_path
  end

  private

  def wait_for_dialog
    Selenium::WebDriver::Wait.new(timeout: 5, ignore: Selenium::WebDriver::Error::NoSuchAlertError)
      .until { page.driver.browser.switch_to.alert }
  end
end
