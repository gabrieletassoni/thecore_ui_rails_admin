# frozen_string_literal: true

require 'minitest/mock'
require_relative 'rails_admin_request_tables'
require_relative 'test_users'

# The load_filters page as admin ann and bob see it: ann's `Mine`, bob's `Bob's` and an ownerless
# `Shared`, all on `user` (UIRA-025, UIRA-026, UIRA-053, UIRA-054).
module LoadFiltersRequests
  extend ActiveSupport::Concern

  included do
    include Devise::Test::IntegrationHelpers
    include TestUsers

    setup do
      @ann = create_user('ann@example.com', admin: true)
      @bob = create_user('bob@example.com')
      @mine = saved_filter('Mine', @ann)
      @bobs = saved_filter("Bob's", @bob)
      @shared = saved_filter('Shared', nil)
      # The dummy app has no asset pipeline, so the full RailsAdmin layout's `_head` raises: render
      # the inner `rails_admin/content` layout instead (docs/agents/test-infrastructure.md).
      @original_layout = RailsAdmin::MainController._layout
      RailsAdmin::MainController.layout 'rails_admin/content'
    end

    teardown { RailsAdmin::MainController.layout @original_layout }
  end

  def saved_filter(name, owner, model: 'User')
    SavedFilter.create!(abstract_model_name: model, name: name, query_string: 'f[admin][1][v]=true', admin_user: owner)
  end

  # A non-admin reaches RailsAdmin only through a role's permissions (thecore_auth_commons): this
  # stands in for a role granting every action.
  def with_access_for_everyone(&)
    full_access = Class.new do
      include CanCan::Ability

      def initialize(_user) = can(:manage, :all)
    end
    Ability.stub(:new, ->(user) { full_access.new(user) }, &)
  end

  # The filter names the load page lists.
  def listed_names
    css_select('li.list-group-item').map { |item| item.text.strip }
  end

  # The listed filter names that carry a delete link.
  def names_with_delete_link
    with_link = css_select('li.list-group-item').select { |item| item.at_css('a[data-method=delete]') }
    with_link.map { |item| item.text.strip }
  end

  # DELETEs +filter+ from the load page of +model+.
  def delete_filter(filter, model: 'user')
    delete rails_admin.load_filters_path(model_name: model, id_to_delete: filter.id)
  end
end
