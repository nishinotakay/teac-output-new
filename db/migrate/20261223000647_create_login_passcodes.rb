class CreateLoginPasscodes < ActiveRecord::Migration[8.1]
  def change
    create_table :login_passcodes do |t|
      t.references :authenticatable, null: false, polymorphic: true
      t.string :challenge_token_digest, null: false
      t.string :passcode_digest, null: false
      t.datetime :expires_at, null: false
      t.integer :failed_attempts, null: false, default: 0
      t.datetime :last_sent_at, null: false
      t.integer :sent_count, null: false, default: 0
      t.datetime :used_at

      t.timestamps

      t.index :challenge_token_digest, unique: true
    end
  end
end
