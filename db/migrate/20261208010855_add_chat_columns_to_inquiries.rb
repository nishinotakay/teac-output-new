class AddChatColumnsToInquiries < ActiveRecord::Migration[6.1]
  def up
    add_column :inquiries, :tenant_id, :bigint
    add_column :inquiries, :status, :integer, null: false, default: 0
    add_column :inquiries, :last_message_at, :datetime, precision: 6
    add_column :inquiries, :user_read_at, :datetime, precision: 6
    add_column :inquiries, :admin_read_at, :datetime, precision: 6

    execute <<~SQL.squish
      UPDATE inquiries
      JOIN users ON users.id = inquiries.user_id
      SET inquiries.tenant_id = users.tenant_id,
          inquiries.last_message_at = inquiries.created_at
    SQL

    change_column_null :inquiries, :tenant_id, false
    change_column_null :inquiries, :last_message_at, false
    add_index :inquiries, [:tenant_id, :last_message_at]
    add_foreign_key :inquiries, :tenants
  end

  def down
    remove_foreign_key :inquiries, :tenants
    remove_index :inquiries, [:tenant_id, :last_message_at]
    remove_column :inquiries, :admin_read_at
    remove_column :inquiries, :user_read_at
    remove_column :inquiries, :last_message_at
    remove_column :inquiries, :status
    remove_column :inquiries, :tenant_id
  end
end