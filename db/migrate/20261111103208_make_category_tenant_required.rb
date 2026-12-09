class MakeCategoryTenantRequired < ActiveRecord::Migration[6.1]
  def up
    # コースの所属欄と所属データがまだ揃わないため、ここでは必須化しない。
    # 所属設定と必須化は、後続の20261206000000で実行する。
  end

  def down
    # この番号を以前に適用したDBでも戻せるよう、NULLを許可する。
    change_column_null :categories, :tenant_id, true
  end
end
