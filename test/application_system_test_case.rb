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

# Chrome 158 and later reject `Storage.clearDataForOrigin` with `origin: '*'`, which
# Capybara 3.40.0 calls at the end of every browser reset. Upstream fixed it in
# teamcapybara/capybara#2868 but has not released it. Clear the open page's storage with
# JavaScript instead, and fall back on clearing every cookie when Chrome rejects the wildcard.
# Delete once a Capybara release after 3.40.0 ships.
Capybara::Selenium::Driver::ChromeDriver.prepend(Module.new do
  private

  #: () -> bool
  def uniform_storage_clear? = false

  #: (String cmd, ?Hash[Symbol, untyped] params) -> untyped
  def execute_cdp(cmd, params = {})
    super
  rescue Selenium::WebDriver::Error::InvalidArgumentError
    raise unless params[:origin] == "*"

    super("Network.clearBrowserCookies")
  end
end)

class ApplicationSystemTestCase < ActionDispatch::SystemTestCase
  driven_by :selenium, using: :headless_chrome, screen_size: [ 1400, 1400 ]
end
