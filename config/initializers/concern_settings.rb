puts 'Settings Concern from ThecoreUiRailsAdmin'
require 'active_support/concern'

# RailsAdmin config of thecore_settings' Setting, moved here from thecore_settings 3.5.0 (thecore
# ADR 0014 kind A, #23). A Secret setting (Setting#secret?) never shows its value: list and export
# print only whether it is set (SET-007), the edit form is an empty password field (SET-008, the
# `setting_value` partial), and a blank save keeps the stored value (thecore_settings' model).
module ThecoreUiRailsAdminSettingsConcern
  extend ActiveSupport::Concern

  # One pretty_value for list, show and export (export_value is pretty_value).
  BASE = proc do
    navigation_label proc { I18n.t('admin.settings.label') }
    navigation_icon 'fa fa-cogs'

    configure :raw do
      pretty_value do
        object = bindings[:object]
        if object.secret?
          object.raw.present? ? '••••••••' : '-'
        else
          value
        end
      end
    end
  end

  LIST = proc do
    list do
      field :enabled
      field :kind
      field :ns
      field :name
      field :raw
      if ::Settings.table_exists?
        nss = ::ThecoreSettings::Setting.distinct.pluck(:ns).map { |ns| :"ns_#{ns.tr('-', '_')}" }
        scopes([nil] + nss)
      end
    end
  end

  EDIT = proc do
    edit do
      field :enabled
      field :label do
        read_only true
        help false
      end
      field :kind do
        read_only true
        help false
      end
      field(:raw) { partial 'setting_value' }
    end
  end

  # RailsAdmin's configuration of the model. Also called by to_prepare after a code reload in
  # development: thecore_settings requires Setting explicitly, so the class is not reloaded and its
  # include is a no-op, while RailsAdmin has reset its configuration (UIRA-062).
  def self.configure_rails_admin(model)
    model.rails_admin(&BASE)
    model.rails_admin(&LIST)
    model.rails_admin(&EDIT)
  end

  included do
    ThecoreUiRailsAdminSettingsConcern.configure_rails_admin(self)

    def display_name
      "#{I18n.t "settings.namespaces.#{ns}", default: ns.titleize}: #{I18n.t "settings.names.#{name}", default: name.titleize}"
    end
  end
end
