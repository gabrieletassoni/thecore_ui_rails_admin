RailsAdmin::Config::Actions.add_action "general_computation", :base, :root do
    show_in_sidebar false
    show_in_navigation false
    breadcrumb_parent [nil]
    # This ensures the action only shows up for Users
    # visible? authorized?
    # Not a member action
    member false
    # Not a colleciton action
    collection false
    # Have a look at https://fontawesome.com/v5/search for available icons
    link_icon 'fas fa-file'
    # The controller which will be used to compute the action and the REST verbs it will respond to
    http_methods [:get, :post] # UIRA-012: only the export screen's load (GET) and upsert (POST)
    # Adding the controller which is needed to compute calls from the ui
    controller do
        proc do # This is needed because we need that this code is re-evaluated each time is called
            if request.format.json?
                # The export screen (app/assets/javascripts/rails_admin/custom/ui.js.erb) sends
                #   { verb: "upsert" | "load", model: "UserPreference",
                #     finders: { user_id: <ignored>, name: "export_<ModelName>" },
                #     fields: { value: [<checkbox ids>] } }   (upsert only)
                # Only the signed-in user's own UserPreference (UIRA-008, UIRA-011, #26): the user_id the
                # request names is ignored, and only `value` is written.
                if params[:model].to_s.camelize != "UserPreference"
                    render json: { message: "Forbidden" }.to_json, status: :forbidden
                    next
                end
                preferences = UserPreference.where(user: current_user, name: params.dig(:finders, :name))
                case params[:verb]
                when "upsert"
                    value = params.fetch(:fields, {}).permit(value: [])[:value]
                    result = preferences.first_or_initialize.update(value: value)
                    if result
                        status = 200
                        message = "User preference saved"
                    else
                        status = 422
                        message = "Error saving user preference: #{result.errors.full_messages.join(", ")}"
                    end
                when "load"
                    result = preferences.first
                    message = result
                    status = result.nil? ? 404 : 200
                else
                    render json: { message: "Unknown verb" }.to_json, status: :bad_request
                    next
                end

                # This is the code that is executed when the action is called
                # It is executed in the context of the controller
                # So you can access all the controller methods
                # and instance variables
                ActionCable.server.broadcast("messages", { topic: :general_computation, status: status, message: message})
                render json: {message: message.presence || "No message"}.to_json, status: status.presence || 200
            end
        end
    end
end