module Abilities
    class ThecoreUiRailsAdmin
        include CanCan::Ability
        def initialize(_user)
            can :access, :rails_admin   # grant access to rails_admin
            can :read, :dashboard       # grant access to the dashboard
        end
    end
end
