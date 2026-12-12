# app/models/saved_filter.rb
class SavedFilter < ApplicationRecord
  belongs_to :admin_user, optional:true, class_name: 'User', foreign_key: :admin_user_id

  # The column is abstract_model_name since the 2025-04-30 rename (UIRA-018, #29).
  validates :abstract_model_name, :name, :query_string, presence: true

  rails_admin do
    # Set invisible
    visible false
  end
end
