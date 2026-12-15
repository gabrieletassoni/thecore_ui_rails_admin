# frozen_string_literal: true

require 'test_helper'

require_relative '../support/rails_admin_request_tables'

# RailsAdmin's delete page says what really happens to each related item (UIRA-059, #47): children
# that block the deletion (dependent: :restrict_with_*) are never announced as deleted.
ActiveRecord::Base.connection.create_table(:delete_notice_parents, force: true) { |t| t.string :name }
%i[delete_notice_restricted delete_notice_destroyed delete_notice_nullified delete_notice_plain].each do |table|
  ActiveRecord::Base.connection.create_table(table, force: true) do |t|
    t.string :name
    t.integer :delete_notice_parent_id
  end
end

class DeleteNoticeRestricted < ApplicationRecord
  self.table_name = 'delete_notice_restricted'
  belongs_to :delete_notice_parent, optional: true
end

class DeleteNoticeDestroyed < ApplicationRecord
  self.table_name = 'delete_notice_destroyed'
  belongs_to :delete_notice_parent, optional: true
end

class DeleteNoticeNullified < ApplicationRecord
  self.table_name = 'delete_notice_nullified'
  belongs_to :delete_notice_parent, optional: true
end

class DeleteNoticePlain < ApplicationRecord
  self.table_name = 'delete_notice_plain'
  belongs_to :delete_notice_parent, optional: true
end

class DeleteNoticeParent < ApplicationRecord
  has_many :delete_notice_restricteds, class_name: 'DeleteNoticeRestricted', dependent: :restrict_with_error
  has_many :delete_notice_destroyeds, class_name: 'DeleteNoticeDestroyed', dependent: :destroy
  has_many :delete_notice_nullifieds, class_name: 'DeleteNoticeNullified', dependent: :nullify
  has_many :delete_notice_plains, class_name: 'DeleteNoticePlain'
  has_many :plain_parents_of_destroyed, through: :delete_notice_destroyeds, source: :delete_notice_parent
end

class DeleteNoticeTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  setup do
    sign_in User.create!(email: "admin-#{SecureRandom.hex(3)}@example.com", password: 'Sup3r$ecret',
                         password_confirmation: 'Sup3r$ecret', admin: true)
    @original_layout = RailsAdmin::MainController._layout
    RailsAdmin::MainController.layout 'rails_admin/content'
    @parent = DeleteNoticeParent.create!(name: 'Parent')
  end

  teardown do
    RailsAdmin::MainController.layout @original_layout
  end

  test 'UIRA-059 a restricted child is listed as blocking the deletion, never as deleted' do
    DeleteNoticeRestricted.create!(name: 'Blocker', delete_notice_parent: @parent)
    DeleteNoticeDestroyed.create!(name: 'Goner', delete_notice_parent: @parent)
    DeleteNoticeNullified.create!(name: 'Keeper', delete_notice_parent: @parent)
    DeleteNoticePlain.create!(name: 'Untouched', delete_notice_parent: @parent)

    get rails_admin.delete_path(model_name: 'delete_notice_parent', id: @parent.id)

    assert_response :success
    assert_select '.delete-notice-blocking', text: /#{Regexp.escape(I18n.t('admin.delete_notice.blocking'))}/
    assert_select '.delete-notice-blocking li', text: /Blocker/
    assert_select '.delete-notice-deleted li', text: /Goner/
    assert_select '.delete-notice-kept li', text: /Keeper/
    assert_select '.delete-notice-deleted li', text: /Blocker/, count: 0
    assert_select 'h4',
                  text: /#{Regexp.escape(I18n.t('admin.form.all_of_the_following_related_items_will_be_deleted'))}/
    assert_no_match(/deleted or orphaned/, response.body)
    assert_no_match(/Untouched/, response.body, 'no dependent: nothing happens to it, not listed')
    # the through association (back to the parent) is in no group
    assert_select '[class^=delete-notice-] li', text: /Parent/, count: 0
  end

  test 'UIRA-059 confirming the delete of a record with a restricted child keeps both and shows the error' do
    blocker = DeleteNoticeRestricted.create!(name: 'Blocker', delete_notice_parent: @parent)

    delete rails_admin.delete_path(model_name: 'delete_notice_parent', id: @parent.id)

    assert_response :not_acceptable
    assert DeleteNoticeParent.exists?(@parent.id)
    assert DeleteNoticeRestricted.exists?(blocker.id)
    assert_select '.alert-danger', text: /Cannot delete record because dependent/
    assert_select '.delete-notice-blocking li', text: /Blocker/
  end

  test 'UIRA-059 a record with no related items shows no groups' do
    get rails_admin.delete_path(model_name: 'delete_notice_parent', id: @parent.id)

    assert_response :success
    assert_select '.delete-notice-blocking', count: 0
    assert_select '.delete-notice-deleted', count: 0
  end
end
