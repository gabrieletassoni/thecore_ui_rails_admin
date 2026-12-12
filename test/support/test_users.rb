# frozen_string_literal: true

# A Devise user with a valid password, as the request and model tests need one.
module TestUsers
  def create_user(email, admin: false)
    User.create!(email: email, password: 'Sup3r$ecret', password_confirmation: 'Sup3r$ecret', admin: admin)
  end
end
