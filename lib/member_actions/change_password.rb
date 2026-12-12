RailsAdmin::Config::Actions.add_action "change_password", :base, :member do
    
    link_icon 'fas fa-shield'
    
    http_methods [:get, :patch]

    # Visible only for the User model
    visible do
        bindings[:object].is_a?(::User)
    end
    # Adding the controller which is needed to compute calls from the ui
    controller do
        proc do
            # if it's a form submission, then update the password
            if request.patch?
                # Anything but two strings reads as blank fields, which Devise refuses (UIRA-055, #33).
                user = params[:user]
                passwords = user.is_a?(ActionController::Parameters) ? user.permit(:password, :password_confirmation) : {}
                if @object.update(password: passwords[:password].to_s, password_confirmation: passwords[:password_confirmation].to_s)
                    # Devise rotates the session on a password change: keep the admin who changed
                    # their own password signed in (UIRA-029).
                    bypass_sign_in(@object) if @object == current_user
                    flash[:success] = I18n.t("admin.actions.change_password.success")
                    redirect_to index_path(model_name: @abstract_model.to_param)
                else
                    # Stay on the change_password page, highlighting the error the same
                    # way RailsAdmin's own edit/new forms do on a validation failure --
                    # @object keeps its errors for the re-rendered form to read. The flash
                    # is deliberately generic (no error list): the view already renders
                    # each field's own errors inline, right next to that field -- listing
                    # the same @object.errors.full_messages again up here would just show
                    # every message twice on a two-field form.
                    flash.now[:error] = I18n.t("admin.actions.change_password.error")
                    render :change_password, status: :not_acceptable
                end
            end
        end
    end
end
