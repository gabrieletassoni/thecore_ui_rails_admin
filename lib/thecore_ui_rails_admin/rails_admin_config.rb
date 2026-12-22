# frozen_string_literal: true

# RailsAdmin's configuration by this gem, and the public hook other ATOMs use for theirs (UIRA-063,
# UIRA-064, #48).
#
# At boot, config/initializers/after_initialize.rb applies the base configuration once and requires
# this gem's actions; other ATOMs require theirs (lib/root_actions, lib/member_actions,
# lib/collection_actions, the shape thecore_generators writes) and give their configuration to
# configure_rails_admin. In development RailsAdmin resets all of it before every code reload and loads
# only the host's config/initializers/rails_admin.rb; then, and only then, reapply_rails_admin_config
# applies the base configuration again, runs the registered blocks and loads again every action file
# already required, in the order they were first required. Production and test never reload, so for
# them this is the boot path as before.
module ThecoreUiRailsAdmin
  # Action files as Thecore ATOMs lay them out.
  ACTION_FILE = %r{/lib/(?:root|member|collection)_actions/[^/]+\.rb\z}
  private_constant :ACTION_FILE

  # Blocks given to configure_rails_admin, by the place they were given from.
  @rails_admin_blocks = {}
  @rails_admin_configured = false
  @rails_admin_reset_pending = false

  class << self
    # Public hook: runs the block with RailsAdmin::Config now and again after every development code
    # reload. For RailsAdmin configuration that is not an action file, e.g. label_methods. Call it from
    # an ATOM's after_initialize. A block given again from the same place (the host's rails_admin.rb,
    # which RailsAdmin loads again at every reload) replaces the earlier one. Name reloadable
    # constants inside the block, never capture them from outside: a captured class goes stale.
    def configure_rails_admin(&block)
      @rails_admin_blocks[block.source_location] = block
      block.call(RailsAdmin::Config)
    end

    # This gem's base configuration (after_initialize at boot; again after a reload).
    def apply_base_rails_admin_config
      config = RailsAdmin::Config
      configure_rails_admin_auth(config)
      configure_rails_admin_display(config)
      exclude_internal_models(config)
      RailsAdmin::Config::Actions::Export.include ExportConcern
      RailsAdmin::Config::Actions::BulkDelete.include BulkDeleteConcern
      # Force RailsAdmin::Config::Actions to initialize its base action list (Dashboard, Index, Show,
      # Edit, ...) before any custom action registers itself: `add_action`'s `@@actions ||= []` means
      # whichever caller touches `@@actions` first decides whether the base actions are ever added. A
      # no-op once initialized.
      config::Actions.all
    end

    # Called with an explicit receiver: RailsAdmin evaluates main_app_name in the controller.
    def main_app_name_setting
      ThecoreSettings::Setting.where(ns: :main, key: :app_name).pick(:raw)
    rescue StandardError
      nil
    end

    # Called at the end of the boot configuration: from now on a RailsAdmin reset is a reload.
    def mark_rails_admin_configured
      @rails_admin_configured = true
    end

    # Called before a code reload. It relies on RailsAdmin's own before_class_unload hook (rails_admin
    # 3.x engine.rb: RailsAdmin::Config.reload!), which resets the configuration, actions included, at
    # the same moment and on the same condition (no cache_classes): loading an action file again over
    # a list that still holds it would raise "Action ... already exists". Check it at a RailsAdmin bump.
    def note_rails_admin_reset
      @rails_admin_reset_pending = true if @rails_admin_configured
    end

    # Called by to_prepare: does something only after a RailsAdmin reset.
    def reapply_rails_admin_config
      return unless @rails_admin_reset_pending

      @rails_admin_reset_pending = false
      apply_base_rails_admin_config
      @rails_admin_blocks.each_value { |block| block.call(RailsAdmin::Config) }
      $LOADED_FEATURES.grep(ACTION_FILE).each { |file| load file }
    end

    private

    # Warden (Devise, scope :user) and CanCanCan.
    def configure_rails_admin_auth(config)
      config.authenticate_with { warden.authenticate! scope: :user }
      config.current_user_method(&:current_user)
      config.authorize_with :cancancan
    end

    # The main.app_name setting, else APP_NAME, else "Thecore", also when the setting can't be read
    # (UIRA-039); no gravatar; display_name first among the label methods.
    def configure_rails_admin_display(config)
      config.main_app_name = proc do |_controller|
        [ThecoreUiRailsAdmin.main_app_name_setting.presence || ENV['APP_NAME'].presence || 'Thecore', '']
      end
      config.show_gravatar = false
      config.label_methods.unshift(:display_name)
    end

    # Framework internals nobody administers row by row. UsedToken (model_driven_api, not a
    # dependency) and OtpChallenge (UIRA-056, #40) by name, so they load without those gems or with an
    # older one; Solid Queue and Solid Cable from the gems' app/models, the files RailsAdmin builds its
    # model list from, so a model added by a new release stays hidden too (#24).
    def exclude_internal_models(config)
      config.excluded_models.push(ActionText::RichText, ActionText::EncryptedRichText, ActiveStorage::Blob,
                                  ActiveStorage::Attachment, ActiveStorage::VariantRecord,
                                  ActionMailbox::InboundEmail, 'UsedToken', 'OtpChallenge')
      %w[solid_queue solid_cable].each do |gem_name|
        spec = Gem.loaded_specs[gem_name] or next
        models_dir = File.join(spec.full_gem_path, 'app', 'models')
        Dir[File.join(models_dir, gem_name, '**', '*.rb')].each do |file|
          config.excluded_models << file.delete_prefix("#{models_dir}/").delete_suffix('.rb').camelize
        end
      end
    end
  end
end
