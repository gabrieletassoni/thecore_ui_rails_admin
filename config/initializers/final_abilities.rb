# frozen_string_literal: true

# thecore_auth_commons' extension point (>= 3.15.0): merged after the database role permissions.
module FinalAbilities
  # No role lifts these rules (UIRA-033, #36): Settings are listed and edited only, Actions only listed.
  class ThecoreUiRailsAdmin
    include CanCan::Ability

    def initialize(user)
      cannot %i[create destroy show], ThecoreSettings::Setting
      cannot %i[create destroy update edit show], Action
      keep_self_edit_to_the_api(user)
    end

    private

    # thecore_auth_commons' self-editable User attributes (AUTH-098) give a non-admin an
    # attribute-level update rule on their own User, which RailsAdmin's edit form does not check
    # (it would save every field): there the own record is not editable; the API, which checks each
    # attribute (model_driven_api MDA-141), and change_password stay (UIRA-060).
    def keep_self_edit_to_the_api(user)
      return if user.nil? || user.admin? || ::ThecoreAuthCommons.self_editable_user_attributes.empty?

      cannot :edit, ::User, id: user.id
    end
  end
end
