# frozen_string_literal: true

# thecore_auth_commons' extension point (>= 3.15.0): merged after the database role permissions.
module FinalAbilities
  # No role lifts these rules (UIRA-033, #36): Settings are listed and edited only, Actions only listed.
  class ThecoreUiRailsAdmin
    include CanCan::Ability

    def initialize(_user)
      cannot %i[create destroy show], ThecoreSettings::Setting
      cannot %i[create destroy update edit show], Action
    end
  end
end
