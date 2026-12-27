require "test_helper"

# Chrome's DevTools protocol sometimes reports a detached DOM node (e.g. right after a
# full-page navigation) as a generic UnknownError instead of StaleElementReferenceError.
# Capybara only retries element checks on the latter, so the former escapes as a flaky
# test failure. Teach it to retry on this one too.
Capybara::Selenium::Driver.prepend(Module.new do
  def invalid_element_errors
    super + [ Selenium::WebDriver::Error::UnknownError ]
  end
end)

# Chrome 158 and newer reject the '*' origin that Capybara 3.40.0 passes to
# Storage.clearDataForOrigin when it resets a session, so every system test
# errors in teardown. This backports teamcapybara/capybara#2868 (commit
# 0a1a87bbce): on that rejection, clear all cookies and the local storage of
# the page being reset. Delete this module and its prepend once a Capybara
# release after 3.40.0 is bundled.
module ClearsChromeStorageWithoutWildcardOrigin
  #: () -> void
  def reset!
    # Use instance variable directly so we avoid starting the browser just to reset the session
    return unless @browser
    return super if chromedriver_version < 73

    close_extra_windows
    origin = navigate_to_blank_page
    clear_browser_data(origin)
  end

  private

  #: () -> void
  def close_extra_windows
    switch_to_window(window_handles.first)
    window_handles.slice(1..).each { |window| close_window(window) }
  end

  # Navigates to about:blank and returns the origin of the page it left. The
  # origin is read inside the alert retry, so an open dialog cannot break it.
  #: () -> String?
  def navigate_to_blank_page
    timer = Capybara::Helpers.timer(expire_in: 10)
    begin
      origin = current_origin
      clear_storage unless uniform_storage_clear?
      @browser.navigate.to("about:blank")
      wait_for_empty_page(timer)
    rescue *unhandled_alert_errors
      accept_unhandled_reset_alert
      retry
    end
    origin
  end

  #: (String?) -> void
  def clear_browser_data(origin)
    execute_cdp("Storage.clearDataForOrigin", origin: "*", storageTypes: storage_types_to_clear)
  rescue Selenium::WebDriver::Error::InvalidArgumentError
    execute_cdp("Network.clearBrowserCookies")
    return unless origin && clear_all_storage?

    execute_cdp("Storage.clearDataForOrigin", origin: origin, storageTypes: "local_storage")
  end

  #: () -> String?
  def current_origin
    origin = Addressable::URI.parse(current_url)&.origin
    origin if origin&.start_with?("http")
  end
end

Capybara::Selenium::Driver::ChromeDriver.prepend(ClearsChromeStorageWithoutWildcardOrigin)

class ApplicationSystemTestCase < ActionDispatch::SystemTestCase
  driven_by :selenium, using: :headless_chrome, screen_size: [ 1400, 1400 ]
end
