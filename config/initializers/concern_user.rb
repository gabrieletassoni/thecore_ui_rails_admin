puts "User Concern from ThecoreUiRailsAdmin"
require "active_support/concern"

module ThecoreUiRailsAdminUserConcern
  extend ActiveSupport::Concern

  def self.password_help
    length = ::User.password_length
    "#{I18n.t("admin.form.required")}. #{I18n.t("admin.form.char_length_of").capitalize} #{length.min}-#{length.max}."
  end

  included do
    has_many :saved_filters, class_name: "SavedFilter", foreign_key: :admin_user_id, dependent: :destroy
    has_many :user_preferences, class_name: "UserPreference", foreign_key: :user_id, dependent: :destroy, inverse_of: :user
    accepts_nested_attributes_for :user_preferences, allow_destroy: true

    # def admin_enum
    #     [["✔",true],['✘',false]]
    # end

    # def locked_enum
    #     [["✔",true],['✘',false]]
    # end
    #

    # locale field is a string which can be chosen from the list of available locales: it and en
    # The default locale is the one set in the I18n.default_locale
    # The locale is used to set the language of the user
    def locale_enum
      [["Italiano", "it"], ["English", "en"]]
    end

    rails_admin do
      navigation_label Proc.new { I18n.t("admin.settings.label") }
      navigation_icon "fa fa-user-circle"
      parent Role
      # desc Proc.new { I18n.t("activerecord.descriptions.user") }

      # Hide fields: :id, :remember_created_at, :sign_in_count, :current_sign_in_at, :last_sign_in_at, :current_sign_in_ip, :last_sign_in_ip, :lock_version, :role_users
      configure :id do
        hide
      end
      configure :remember_created_at do
        hide
      end
      configure :sign_in_count do
        hide
      end
      configure :current_sign_in_at do
        hide
      end
      configure :last_sign_in_at do
        hide
      end
      configure :current_sign_in_ip do
        hide
      end
      configure :last_sign_in_ip do
        hide
      end
      configure :lock_version do
        hide
      end
      configure :role_users do
        hide
      end
      configure :saved_filters do
        hide
      end
      configure :user_preferences do
        hide
      end
      configure :auth_source do
        read_only true
      end
      # thecore_auth_commons >= 3.16.0 bookkeeping (UIRA-042): the OAuth identity is technical and
      # hidden; what LDAP gave or locked is shown, never edited by hand.
      configure :oauth_provider do
        hide
      end
      configure :oauth_uid do
        hide
      end
      configure :admin_granted_by_ldap do
        read_only true
      end
      configure :locked_by_ldap do
        read_only true
      end

      update do
        configure :password do
          hide
        end
        configure :password_confirmation do
          hide
        end
      end

      create do
        configure :password do
          required true
          # Devise 5 declares the password length limits as Procs, which
          # RailsAdmin's generic help compares with Integers: the create form
          # raised "comparison of Integer with Proc failed". Same text as
          # before, read from User.password_length on every render.
          help { ThecoreUiRailsAdminUserConcern.password_help }
        end
        configure :password_confirmation do
          required true
        end
      end
    end
  end
end
