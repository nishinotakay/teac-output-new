class EnforceCategoryTenantAfterCourses < ActiveRecord::Migration[6.1]
  def up
    execute('UPDATE categories INNER JOIN courses ON courses.id = categories.course_id SET categories.tenant_id = courses.tenant_id WHERE categories.tenant_id IS NULL')

    change_column_null :categories, :tenant_id, false
  end

  def down
    change_column_null :categories, :tenant_id, true
  end
end
