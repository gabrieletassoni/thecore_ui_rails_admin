RailsAdmin::Config::Actions.add_action "test_ldap_server", :base, :member do
  link_icon "fas fa-circle-check"

  http_methods [:get, :post]

  # Visible only for the User model
  visible do
    bindings[:object].is_a?(::LdapServer)
  end
  # Adding the controller which is needed to compute calls from the ui
  controller do
    proc do
      failed = ->(reason) do
        @status = "danger"
        @message = I18n.t("admin.actions.test_ldap_server.error", error: reason)
      end

      @ldap = ::LdapServer.find(@object.id)
      connection = @ldap.test_connection

      if connection.success?
        @status = "success"
        @message = I18n.t("admin.actions.test_ldap_server.success")

        # From the UI the user can test a user's credentials too, and see the LDAP answer: only
        # against a server whose own test succeeded.
        if request.xhr? && request.post? && params[:email].present? && params[:password].present?
          begin
            Rails.logger.debug("LDAP Test: Attempting to authenticate user #{params[:email]}")
            authenticator = Ldap::Authenticator.new(
              email: params[:email],
              password: params[:password],
            )
            @ldap_user = authenticator.auth_on_single_server(@ldap)
            # LDAP answers binary strings: shown as UTF-8, invalid bytes replaced by U+FFFD (UIRA-031).
            as_utf8 = lambda do |v|
              v.to_s.dup.force_encoding("UTF-8").encode("UTF-8", invalid: :replace, undef: :replace, replace: "�")
            end
            @ldap_attributes = {}

            if @ldap_user.present?
              @ldap_dn = as_utf8.call(@ldap_user.dn)
              @ldap_user.each_attribute do |key, values|
                @ldap_attributes[key] = values.map(&as_utf8)
              end
              Rails.logger.debug("LDAP Test: Authentication result for user #{params[:email]}: #{@ldap_user.inspect}")

              @message += " " + I18n.t("admin.actions.test_ldap_server.auth_success", email: params[:email])
            else
              @message += " " + I18n.t("admin.actions.test_ldap_server.auth_failure", email: params[:email])
              @status = "warning"
            end
          # Only connection errors are the server's answer (net-ldap raises the bare Errno for a
          # single host it cannot reach); anything else is a real bug.
          rescue Net::LDAP::Error, SystemCallError => e
            failed.call(e.message)
          end
        end
      else
        # A refused bind, no admin credentials, an unreachable host (LdapServer#test_connection).
        failed.call(connection.message)
      end
    end
  end
end
