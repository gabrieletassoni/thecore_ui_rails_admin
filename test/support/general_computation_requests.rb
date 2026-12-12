# frozen_string_literal: true

require_relative 'rails_admin_request_tables'

Dir[File.expand_path('../../db/migrate/*user_preferences*.rb', __dir__)].each { |file| require file }

# Requests to general_computation as the export screen sends them, signed in as admin ann
# (bob is another user), with the gem's user_preferences migrations run inside the test.
module GeneralComputationRequests
  extend ActiveSupport::Concern

  included do
    include Devise::Test::IntegrationHelpers

    setup do
      ActiveRecord::Migration.suppress_messages do
        CreateUserPreferences.new.migrate(:up)
        AddUniqueIndexToUserPreferences.new.migrate(:up)
      end
      UserPreference.reset_column_information
      @ann = create_user('ann@example.com', admin: true)
      @bob = create_user('bob@example.com')
      sign_in @ann
    end
  end

  ACCEPT_JSON = { 'Accept' => 'application/json' }.freeze
  JSON_HEADERS = ACCEPT_JSON.merge('Content-Type' => 'application/json').freeze

  def create_user(email, admin: false)
    User.create!(email: email, password: 'Sup3r$ecret', password_confirmation: 'Sup3r$ecret', admin: admin)
  end

  # A JSON POST, as the export screen's Save Selected Fields as Default sends it.
  def post_json(verb, finders, fields = {}, model: 'UserPreference')
    post rails_admin.general_computation_path,
         params: { verb: verb, model: model, finders: finders, fields: fields }.to_json,
         headers: JSON_HEADERS
  end

  def post_upsert(finders, fields, model: 'UserPreference')
    post_json('upsert', finders, fields, model: model)
  end

  # A GET with query-string params, as the export screen's preload sends it.
  def get_load(finders, model: 'UserPreference')
    get rails_admin.general_computation_path,
        params: { verb: 'load', model: model, finders: finders },
        headers: ACCEPT_JSON
  end

  def export_user_values(user)
    UserPreference.where(user: user, name: 'export_User').pluck(:value)
  end
end
