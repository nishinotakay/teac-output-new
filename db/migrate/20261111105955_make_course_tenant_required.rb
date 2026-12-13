class MakeCourseTenantRequired < ActiveRecord::Migration[6.1]
  def up
    null_course_count = select_value('SELECT COUNT(*) FROM courses WHERE tenant_id IS NULL').to_i
    tenant_count = select_value('SELECT COUNT(*) FROM tenants').to_i

    # 複数テナントでは所属先を自動で決められない
    raise '複数テナントがあります。courses.tenant_id の割り当てを決めてから実行してください' if null_course_count.positive? && tenant_count > 1

    first_tenant_id = select_value('SELECT id FROM tenants ORDER BY id LIMIT 1')

    execute("UPDATE courses SET tenant_id = #{first_tenant_id.to_i} WHERE tenant_id IS NULL") if first_tenant_id

    change_column_null :courses, :tenant_id, false
  end

  def down
    change_column_null :courses, :tenant_id, true
  end
end
