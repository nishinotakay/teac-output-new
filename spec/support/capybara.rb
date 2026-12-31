Capybara.default_driver    = :selenium_chrome
Capybara.javascript_driver = :selenium_chrome
# モーダルの表示アニメーション中に入力すると文字が欠け、結果が毎回変わるため
Capybara.disable_animation = true

Capybara.register_driver :selenium_chrome do |app|
  options = ::Selenium::WebDriver::Chrome::Options.new

  options.add_argument('--headless')
  options.add_argument('--no-sandbox')
  options.add_argument('--disable-gpu')
  options.add_argument('--window-size=1400,1400')
  options.binary = '/usr/bin/chromium'

  service = Selenium::WebDriver::Service.chrome(path: '/usr/bin/chromedriver')

  Capybara::Selenium::Driver.new(app, browser: :chrome, options: options, service: service)
end
