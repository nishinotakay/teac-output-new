class CreateInquiryMessages < ActiveRecord::Migration[6.1]
  def change
    create_table :inquiry_messages do |t|
      t.references :inquiry, null: false, foreign_key: true, index: false
      t.references :sender, null: false, polymorphic: true
      t.text :content, null: false

      t.timestamps

      t.index [:inquiry_id, :id]
    end
  end
end