# frozen_string_literal: true

require 'test_helper'
require_relative 'support/rails_admin_request_tables'

# LdapServer's RailsAdmin configuration (UIRA-057, #41), moved here from thecore_auth_commons 3.16.0,
# and the User fields thecore_auth_commons 3.16.0 added (UIRA-042).
class LdapServerRailsAdminTest < ActiveSupport::TestCase
  setup { @config = RailsAdmin.config(LdapServer) }

  test 'UIRA-057 LdapServer sits in Settings with its icon' do
    assert_equal I18n.t('admin.settings.label'), @config.navigation_label
    assert_equal 'fa fa-passport', @config.navigation_icon
  end

  test 'UIRA-057 the admin password is a password field, the transport a translated choice, use_ssl hidden' do
    assert_equal :password, @config.edit.fields.find { |f| f.name == :admin_password }.type
    transport = @config.edit.fields.find { |f| f.name == :transport }
    assert_equal :enum, transport.type
    assert_equal [['LDAP in chiaro (es. 389)', 'plain'], ['LDAPS, certificato non verificato', 'ldaps_unverified'],
                  ['LDAPS, verificato con la CA del cliente', 'ldaps_customer_ca'],
                  ['LDAPS, verificato con le CA di sistema', 'ldaps_system_ca']],
                 I18n.with_locale(:it) { LdapServer.new.transport_enum }
    assert_equal :text, @config.edit.fields.find { |f| f.name == :ca_certificate }.type
    assert_not @config.edit.fields.find { |f| f.name == :use_ssl }.visible?
  end

  test 'UIRA-042 the OAuth identity is hidden, what LDAP gave or locked is read-only' do
    fields = RailsAdmin.config(User).edit.fields.index_by(&:name)

    assert_not fields[:oauth_provider].visible?
    assert_not fields[:oauth_uid].visible?
    assert fields[:admin_granted_by_ldap].read_only?
    assert fields[:locked_by_ldap].read_only?
  end
end
