# frozen_string_literal: true

require 'active_support/concern'

# LdapServer's RailsAdmin configuration (UIRA-057), moved here from thecore_auth_commons in its
# 3.16.0 (auth_commons#45, thecore ADR 0014 kind A): this gem is where both sides are loaded.
module ThecoreUiRailsAdminLdapServerConcern
  extend ActiveSupport::Concern

  included do
    # The transports thecore_auth_commons knows (AUTH-078), with their translated labels.
    def transport_enum
      ::LdapServer::TRANSPORTS.map { |key| [I18n.t("thecore_auth_commons.ldap_transports.#{key}"), key] }
    end

    rails_admin do
      navigation_label I18n.t('admin.settings.label')
      navigation_icon 'fa fa-passport'
      # Write-only (host ADR 0046 point 10): shown only in the edit form, empty; a blank submit keeps
      # the stored value.
      configure :admin_password, :password
      configure :transport, :enum
      configure :ca_certificate, :text
      # transport says it all; use_ssl stays only for API clients (AUTH-078).
      configure :use_ssl do
        hide
      end
    end
  end
end
