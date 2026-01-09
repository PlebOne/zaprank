source "https://rubygems.org"

# Rails 8.0+
gem "rails", "~> 8.1"

# Core Rails components
gem "propshaft"
gem "pg", "~> 1.1"
gem "puma", ">= 5.0"

# Hotwire stack
gem "importmap-rails"
gem "turbo-rails"
gem "stimulus-rails"

# Styling
gem "tailwindcss-rails"

# Solid stack - PostgreSQL-backed everything (NO Redis)
gem "solid_cache"
gem "solid_queue"
gem "solid_cable"

# Charts and data visualization
gem "chartkick"
gem "groupdate"

# JSON handling and websockets
gem "faye-websocket"
gem "oj"

# Deployment
gem "kamal", require: false
gem "thruster", require: false

# Utilities
gem "tzinfo-data", platforms: %i[ windows jruby ]

group :development, :test do
  gem "debug", platforms: %i[ mri windows ], require: "debug/prelude"
  gem "brakeman", require: false
  gem "rubocop-rails-omakase", require: false
end

group :development do
  gem "web-console"
end
