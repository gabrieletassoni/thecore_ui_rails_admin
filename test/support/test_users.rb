# frozen_string_literal: true

# A Devise user with a valid password, as the request and model tests need one.
module TestUsers
  PASSWORD = 'Sup3r$ecret'

  def create_user(email, admin: false)
    User.create!(email: email, password: PASSWORD, password_confirmation: PASSWORD, admin: admin)
  end
end
