class MakeCourseTenantRequired < ActiveRecord::Migration[6.1]
  def up
    # 所属先（tenant_id）が未設定のコースを数える。.to_iで取得結果を整数にする。
    null_course_count = select_value('SELECT COUNT(*) FROM courses WHERE tenant_id IS NULL').to_i
    # 所属先の候補となるテナントが何件あるかを数える。
    tenant_count = select_value('SELECT COUNT(*) FROM tenants').to_i

    # 未所属コースが1件以上あり、テナントが2件以上なら、所属先を自動では決められない。
    # 誤った所属を設定しないよう、raiseで理由を表示して処理を止める。
    raise '複数テナントがあります。courses.tenant_id の割り当てを決めてから実行してください' if null_course_count.positive? && tenant_count > 1

    # 所属先として使う、最小IDのテナントを取得する。
    first_tenant_id = select_value('SELECT id FROM tenants ORDER BY id LIMIT 1')

    # そのテナントが存在する場合、未所属コースに設定する。
    execute("UPDATE courses SET tenant_id = #{first_tenant_id.to_i} WHERE tenant_id IS NULL") if first_tenant_id

    # コースの所属先を必須にする。
    change_column_null :courses, :tenant_id, false
  end

  def down
    # このマイグレーションを戻すときは、所属先の未設定（NULL）を許可する。
    change_column_null :courses, :tenant_id, true
  end
end
