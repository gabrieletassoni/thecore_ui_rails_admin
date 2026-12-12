# app/models/saved_filter.rb
class SavedFilter < ApplicationRecord
  belongs_to :admin_user, optional:true, class_name: 'User', foreign_key: :admin_user_id

  validates :abstract_model_name, :name, :query_string, presence: true

  # A user's own filters and the shared ones, ownerless from before owners existed (UIRA-019, #30).
  scope :visible_to, ->(user) { where(admin_user_id: [user.id, nil]) }
  # A user deletes their own filters; only an admin deletes a shared one (UIRA-019, #30).
  scope :deletable_by, ->(user) { user.admin? ? visible_to(user) : where(admin_user_id: user.id) }

  rails_admin do
    # Set invisible
    visible false
  end
end
