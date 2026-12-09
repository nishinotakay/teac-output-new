class EnforceCategoryTenantAfterCourses < ActiveRecord::Migration[6.1]
  def up
    # コースの所属設定後に、未所属カテゴリーへ親コースの所属先を設定する。
    # すでに所属先が設定されているカテゴリーは変更しない。
    execute('UPDATE categories INNER JOIN courses ON courses.id = categories.course_id SET categories.tenant_id = courses.tenant_id WHERE categories.tenant_id IS NULL')

    # 所属先を設定した後、未設定（NULL）を禁止する。
    change_column_null :categories, :tenant_id, false
  end

  def down
    # 適用前から所属必須だったDBの制約まで解除しないよう、自動では戻さない。
    raise ActiveRecord::IrreversibleMigration,
      '適用前から所属必須の環境もあるため、戻す場合はDBの状態を確認してください'
  end
end
