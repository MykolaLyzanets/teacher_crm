# frozen_string_literal: true

require 'capybara/rspec'
require 'selenium/webdriver'
require 'webdrivers'

Capybara.default_max_wait_time = 10
Capybara.server = :puma, { Silent: true }
Capybara.disable_animation = true
Capybara.app_host = nil

Capybara.register_driver :selenium_chrome_headless do |app|
  options = Selenium::WebDriver::Chrome::Options.new
  options.add_argument('--headless=new')
  options.add_argument('--no-sandbox')
  options.add_argument('--disable-gpu')
  options.add_argument('--disable-dev-shm-usage')
  options.add_argument('--window-size=1400,1000')
  options.binary = '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome'

  service = Selenium::WebDriver::Chrome::Service.new(path: Webdrivers::Chromedriver.driver_path)
  driver = Capybara::Selenium::Driver.new(app, browser: :chrome, options:, service:)

  # Chrome 158 + Capybara clear_storage uses origin "*", which CDP rejects.
  def driver.clear_storage
    browser.navigate.to('about:blank')
  rescue StandardError
    nil
  end

  def driver.reset!
    @browser&.manage&.delete_all_cookies
    clear_storage
  rescue StandardError
    @browser&.quit
    @browser = nil
  end

  driver
end

Capybara.javascript_driver = :selenium_chrome_headless
Capybara.default_driver = :rack_test

RSpec.configure do |config|
  config.include Devise::Test::IntegrationHelpers, type: :feature

  config.before(:each, type: :feature) do
    Capybara.current_driver = Capybara.javascript_driver
  end

  config.after(:each, type: :feature) do
    Capybara.reset_sessions!
    Capybara.use_default_driver
  end
end
