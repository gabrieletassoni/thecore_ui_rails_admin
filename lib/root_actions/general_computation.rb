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
            # A non-JSON GET renders the empty General Computation page (UIRA-012).
            next unless request.format.json?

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
            # finders and fields are objects and the name is text, or absent (UIRA-052, #27).
            finders, fields = params.values_at(:finders, :fields)
            name = finders[:name] if finders.is_a?(ActionController::Parameters)
            unless [finders, fields].all? { |part| part.nil? || part.is_a?(ActionController::Parameters) } &&
                   (name.nil? || name.is_a?(String))
                render json: { message: "Malformed request" }.to_json, status: :bad_request
                next
            end
            preferences = UserPreference.where(user: current_user, name: name)
            case params[:verb]
            when "upsert"
                value = fields&.permit(value: [])&.dig(:value)
                preference = preferences.first_or_initialize
                if value != []
                    preference.update(value: value)
                elsif name.blank?
                    preference.errors.add(:name, :blank)
                else
                    # No field selected means no defaults (UIRA-009, #27).
                    preferences.delete_all
                end
                # A failed save answers 422 with the validation messages (UIRA-051, #27).
                if preference.errors.empty?
                    status = 200
                    message = "User preference saved"
                else
                    status = 422
                    message = "Error saving user preference: #{preference.errors.full_messages.join(", ")}"
                end
            when "load"
                result = preferences.first
                message = result
                status = result.nil? ? 404 : 200
            else
                render json: { message: "Unknown verb" }.to_json, status: :bad_request
                next
            end

            # Only to the requesting user's own stream (UIRA-050, #39).
            GeneralComputationChannel.broadcast_to(current_user, { topic: :general_computation, status: status, message: message })
            render json: {message: message.presence || "No message"}.to_json, status: status.presence || 200
        end
    end
end