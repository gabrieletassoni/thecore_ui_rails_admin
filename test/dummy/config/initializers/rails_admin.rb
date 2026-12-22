# frozen_string_literal: true

# Every host app has this file (rails_admin:install writes it): in development RailsAdmin reloads it
# after resetting its configuration at every code reload (UIRA-062).
RailsAdmin.config do |_config|
  # The Dummy app keeps RailsAdmin's defaults.
end
