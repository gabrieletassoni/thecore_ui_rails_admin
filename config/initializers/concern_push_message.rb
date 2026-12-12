require 'active_support/concern'

module ThecoreUiRailsAdminPushMessageConcern
  extend ActiveSupport::Concern

  included do
    rails_admin do
      # Technical: out of the menu (UIRA-044, #44); the push test action keeps working.
      visible false
      navigation_label 'Push Notifications'
      navigation_icon 'fa fa-envelope'

      parent PushSubscriber

      configure :created_at do
        hide
      end
      configure :updated_at do
        hide
      end
    end
  end
end
