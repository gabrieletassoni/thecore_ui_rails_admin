# One preference per name per user, enforced by the database (UIRA-002, #25): the model's
# uniqueness validation alone lets two concurrent saves both through. Duplicates already stored are
# deleted first, keeping each user's most recently updated row (the highest id on a tie).
class AddUniqueIndexToUserPreferences < ActiveRecord::Migration[8.1]
  def up
    execute <<~SQL.squish
      DELETE FROM user_preferences older
      USING user_preferences newer
      WHERE older.user_id = newer.user_id
        AND older.name = newer.name
        AND (older.updated_at, older.id) < (newer.updated_at, newer.id)
    SQL
    add_index :user_preferences, %i[user_id name], unique: true, if_not_exists: true
  end

  def down
    remove_index :user_preferences, %i[user_id name], if_exists: true
  end
end
