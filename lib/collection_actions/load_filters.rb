require 'uri'

RailsAdmin::Config::Actions.add_action "load_filters", :base, :collection do
    link_icon 'fas fa-upload'
    
    http_methods [:get, :delete]

    # Shown on every model list the user may load filters for
    visible do
        authorized?
    end
    # Adding the controller which is needed to compute calls from the ui
    controller do
        proc do # This is needed because we need that this code is re-evaluated each time is called
            # The current model's filters, namespaced ones included (UIRA-025, #32).
            model_filters = SavedFilter.where(abstract_model_name: @abstract_model.model_name)
            # Only a DELETE deletes, and only a filter of this model the user may delete: any other id
            # answers 404, like an unknown one (UIRA-026, UIRA-054).
            deletable = model_filters.deletable_by(current_user)
            if request.delete? && params[:id_to_delete]
                deletable.find(params[:id_to_delete]).destroy
                # 303 back to the list: Turbo, which takes over rails-ujs' DELETE, needs a redirect.
                flash[:success] = "Filter deleted!"
                redirect_to load_filters_path(model_name: @abstract_model.to_param), status: :see_other
                next
            end
            @saved_filters = model_filters.visible_to(current_user)
            # The delete link shows only on these (UIRA-054).
            @deletable_filter_ids = deletable.ids
        end
    end
end