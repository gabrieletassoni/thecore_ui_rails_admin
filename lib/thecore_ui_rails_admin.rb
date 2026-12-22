require "thecore_ui_commons"
require "rails_admin"
require "rails_admin-i18n"

require "thecore_ui_rails_admin/engine"
require "thecore_ui_rails_admin/rails_admin_config"

require "rails_admin_filter_controller_helper"

module ThecoreUiRailsAdmin
  # Path of the background jobs monitor the active_job_monitor root action embeds: the one
  # thecore_background_jobs mounts (ThecoreBackgroundJobs.monitor_path, Mission Control at /jobs,
  # since 3.1.0). With an older thecore_background_jobs, which lacks the method, the same default:
  # RAILS_RELATIVE_URL_ROOT + "/jobs".
  def self.jobs_monitor_path
    if defined?(ThecoreBackgroundJobs) && ThecoreBackgroundJobs.respond_to?(:monitor_path)
      ThecoreBackgroundJobs.monitor_path
    else
      "#{ENV.fetch("RAILS_RELATIVE_URL_ROOT", "/")}/jobs".squeeze("/")
    end
  end
end
