class AddUniqueIndexToCategoriesOnCourseIdAndName < ActiveRecord::Migration[6.1]
  def change
    add_index :categories, [:course_id, :name], unique: true
  end
end
