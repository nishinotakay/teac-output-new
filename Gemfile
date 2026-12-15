# frozen_string_literal: true

source 'https://rubygems.org'
git_source(:github) { |repo| "https://github.com/#{repo}.git" }

# ページネーション
gem 'bootstrap5-kaminari-views', '~> 0.0.1'
gem 'kaminari', '~> 1.2', '>= 1.2.1'

gem 'enum_help'

# 画像保存に必要
gem 'carrierwave'

ruby '4.0.10'

# Bundle edge Rails instead: gem 'rails', github: 'rails/rails', branch: 'main'
gem 'rails', '~> 8.1.4'
# Use mysql as the database for Active Record
gem 'mysql2', '~> 0.5'
# Use Puma as the app server
gem 'puma', '~> 6.6'
# Use SCSS for stylesheets
gem 'sass-rails', '>= 6'
# Transpile app-like JavaScript. Read more: https://github.com/shakacode/shakapacker
gem 'shakapacker', '~> 10.3'
# Turbolinks makes navigating your web application faster. Read more: https://github.com/turbolinks/turbolinks
gem 'turbolinks', '~> 5'
# Build JSON APIs with ease. Read more: https://github.com/rails/jbuilder
gem 'jbuilder', '~> 2.7'
gem 'jquery-rails' # 10/6追加
gem 'rexml', '~> 3.2', '>= 3.2.4'
# Use Redis adapter to run Action Cable in production
# gem 'redis', '~> 4.0'
# Use Active Model has_secure_password
# gem 'bcrypt', '~> 3.1.7'

# Use Active Storage variant
# gem 'image_processing', '~> 1.2'

# Reduces boot times through caching; required in config/boot.rb
gem 'bootsnap', '>= 1.9.3', require: false

gem 'devise'
gem 'devise-bootstrap-views', '~> 1.0'
gem 'devise-i18n'
gem 'rails-i18n', '~> 8.0'

gem 'rack-cors'          # CORS 制御
gem 'jwt'                # JWT 認証
gem 'googleauth', '~> 1.17.1'

gem 'dotenv-rails'
gem 'rinku'
gem 'draper'
gem 'omniauth-line'
gem 'omniauth', '~> 2.0'
gem 'omniauth-google-oauth2'
gem 'omniauth-rails_csrf_protection'
gem 'omniauth-facebook'
gem 'stripe'

group :development, :test do
  # ERD生成
  gem 'rails-erd'
  # コードフォーマッター
  gem 'rubocop'
  gem 'rubocop-capybara'
  gem 'rubocop-factory_bot'
  gem 'rubocop-rspec'
  gem 'rubocop-rspec_rails'
  # コンソールツール
  gem 'database_cleaner'
  gem 'factory_bot_rails'
  gem 'letter_opener_web', '~> 1.0'
  gem 'pry-rails'
  gem 'rspec-rails'
  # ファクトリーボットの為、導入
  gem 'faker'
end

group :development do
  # Access an interactive console on exception pages or by calling 'console' anywhere in the code.
  gem 'web-console', '>= 4.1.0'
  # Display performance information such as SQL time and flame graphs for each request in your browser.
  # Can be configured to work on production as well see: https://github.com/MiniProfiler/rack-mini-profiler/blob/master/README.md
  gem 'listen', '~> 3.3'
  gem 'rack-mini-profiler', '~> 2.0'
  # Spring speeds up development by keeping your application running in the background. Read more: https://github.com/rails/spring
  gem 'spring'
end

group :test do
  # Adds support for Capybara system testing and selenium driver
  # 結合テスト用ツール
  gem 'capybara'
  gem 'launchy', '~> 2.4.3' # 追記
  gem 'selenium-webdriver'
  gem 'turnip'
  gem 'webdrivers' # 追記
  gem 'webrick'
  # Coverage
  # カバレッジ測定ツール
  gem 'simplecov'

  # 脆弱性チェックツール
  gem 'brakeman'

  # N+1問題検出ツール
  gem 'bullet'
end

# Windows does not include zoneinfo files, so bundle the tzinfo-data gem
gem 'tzinfo-data', platforms: %i[mingw mswin x64_mingw jruby]

gem 'ffi', '~> 1.15'
