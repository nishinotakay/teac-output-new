class MakeCourseTenantRequired < ActiveRecord::Migration[6.1]
  def up
    first_tenant_id = select_value('SELECT id FROM tenants ORDER BY id LIMIT 1')
    execute("UPDATE courses SET tenant_id = #{first_tenant_id.to_i} WHERE tenant_id IS NULL") if first_tenant_id
    change_column_null :courses, :tenant_id, false
  end

  def down
    change_column_null :courses, :tenant_id, true
  end
end
