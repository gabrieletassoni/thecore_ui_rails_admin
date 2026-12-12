# frozen_string_literal: true

# Runs thecore_auth_commons' LDAP user import now (UIRA-058, #42; auth_commons AUTH-081): the GET
# shows what it does, the POST enqueues BackgroundLdapImportJob and goes back to the servers' list.
# Who may run it is the Ability's :import_ldap_users on LdapServer (admins).
RailsAdmin::Config::Actions.add_action 'import_ldap_users', :base, :collection do
  link_icon 'fas fa-users-rays'
  http_methods %i[get post]

  visible do
    bindings[:abstract_model].model == LdapServer && authorized?
  end

  controller do
    proc do
      # Only the LDAP servers list: RailsAdmin routes a collection action on every model.
      next head(:not_found) unless @abstract_model.model == LdapServer

      if request.post?
        BackgroundLdapImportJob.perform_later
        flash[:success] = I18n.t('admin.actions.import_ldap_users.queued')
        redirect_to index_path(model_name: @abstract_model.to_param), status: :see_other
      end
    end
  end
end
