require 'rails_helper'
require 'securerandom'

unless Rails.env.test? && ActiveRecord::Base.connection.current_database == 'test_db'
  raise 'Migration spec requires the test environment and the base connection to test_db'
end

category_tenant_migration_paths = %w[
  20261111064534_add_tenant_to_categories
  20261111103208_make_category_tenant_required
  20261111104041_add_tenant_to_courses
  20261111105955_make_course_tenant_required
  20261206000000_enforce_category_tenant_after_courses
].sort
category_tenant_migration_paths.each { |path| require Rails.root.join('db/migrate', path) }

class CategoryTenantOrderDatabase < ActiveRecord::Base
  self.abstract_class = true
end

RSpec.describe 'カテゴリー所属設定の移行順序' do
  let(:database_name) { "category_order_migration_test_#{Process.pid}_#{SecureRandom.hex(4)}" }
  let(:connection) { CategoryTenantOrderDatabase.connection }

  before do
    unless Rails.env.test? && ActiveRecord::Base.connection.current_database == 'test_db'
      raise 'Migration spec requires the test environment and the base connection to test_db'
    end

    database_config = ActiveRecord::Base.connection_db_config.configuration_hash
    CategoryTenantOrderDatabase.establish_connection(database_config)
    CategoryTenantOrderDatabase.connection.create_database(database_name, charset: 'utf8mb4')
    CategoryTenantOrderDatabase.establish_connection(database_config.merge(database: database_name))
    unless connection.current_database == database_name && database_name.match?(/\Acategory_order_migration_test_\d+_[0-9a-f]+\z/)
      raise 'Refusing to change tables outside the isolated migration test database'
    end

    connection.create_table(:tenants)
    connection.create_table(:courses) do |table|
      table.string :name
      table.timestamps null: true
    end
    connection.create_table(:categories) do |table|
      table.bigint :course_id, null: false
      table.string :name
      table.timestamps null: true
    end
    connection.add_foreign_key :categories, :courses
  end

  after do
    CategoryTenantOrderDatabase.remove_connection
    puts "Isolated migration test database retained: #{database_name}"
  end

  def apply_migration(migration_class, direction = :up)
    migration_instance = migration_class.new
    isolated_connection = connection
    migration_instance.define_singleton_method(:connection) { isolated_connection }
    migration_instance.migrate(direction)
  end

  def nullable?(table_name)
    connection.columns(table_name).find { |column| column.name == 'tenant_id' }.null
  end

  def tenant_ids(table_name)
    connection.select_values("SELECT tenant_id FROM #{table_name} ORDER BY id").map { |value| value&.to_i }
  end

  def prepare_existing_records
    connection.execute("INSERT INTO courses (id, name, created_at, updated_at) VALUES (10, 'Ruby基礎', '2026-01-01', '2026-02-01')")
    connection.execute("INSERT INTO categories (id, course_id, name, created_at, updated_at) VALUES (20, 10, '基本文法', '2026-03-01', '2026-04-01')")
  end

  def apply_course_migrations
    apply_migration(AddTenantToCourses)
    apply_migration(MakeCourseTenantRequired)
  end

  it 'コースに所属欄がない既存データ入りDBでも番号順に所属を補完し、名前・日時・関連を保持する' do
    connection.execute('INSERT INTO tenants (id) VALUES (42)')
    prepare_existing_records
    original_courses = connection.select_rows('SELECT id, name, created_at, updated_at FROM courses')
    original_categories = connection.select_rows('SELECT id, course_id, name, created_at, updated_at FROM categories')
    expect(connection.column_exists?(:courses, :tenant_id)).to be(false)

    [AddTenantToCategories, MakeCategoryTenantRequired, AddTenantToCourses,
     MakeCourseTenantRequired, EnforceCategoryTenantAfterCourses].each { |migration_class| apply_migration(migration_class) }

    expect(tenant_ids('courses')).to eq([42])
    expect(tenant_ids('categories')).to eq([42])
    expect(nullable?(:courses)).to be(false)
    expect(nullable?(:categories)).to be(false)
    expect(connection.select_rows('SELECT id, name, created_at, updated_at FROM courses')).to eq(original_courses)
    expect(connection.select_rows('SELECT id, course_id, name, created_at, updated_at FROM categories')).to eq(original_categories)
    expect { connection.execute('INSERT INTO categories (course_id, tenant_id) VALUES (10, NULL)') }
      .to raise_error(ActiveRecord::NotNullViolation)
  end

  it '旧番号ではカテゴリーを必須化せずコースの所属設定を待つ' do
    prepare_existing_records
    apply_migration(AddTenantToCategories)

    apply_migration(MakeCategoryTenantRequired)

    expect(tenant_ids('categories')).to eq([nil])
    expect(nullable?(:categories)).to be(true)
    expect(connection.column_exists?(:courses, :tenant_id)).to be(false)
  end

  it '旧マイグレーションまで適用済みのDBでは後続を適用しても既存の所属やレコードを変えない' do
    connection.execute('INSERT INTO tenants (id) VALUES (42)')
    prepare_existing_records
    apply_migration(AddTenantToCategories)
    apply_course_migrations
    connection.execute('UPDATE categories SET tenant_id = 42')
    connection.change_column_null(:categories, :tenant_id, false)
    original_categories = connection.select_rows('SELECT * FROM categories ORDER BY id')

    2.times { apply_migration(EnforceCategoryTenantAfterCourses) }

    expect(connection.select_rows('SELECT * FROM categories ORDER BY id')).to eq(original_categories)
    expect(nullable?(:categories)).to be(false)
  end

  it '未所属カテゴリーだけ親コースから補完し、設定済みの所属は上書きしない' do
    connection.execute('INSERT INTO tenants (id) VALUES (42), (84)')
    prepare_existing_records
    apply_migration(AddTenantToCategories)
    apply_migration(AddTenantToCourses)
    connection.execute('UPDATE courses SET tenant_id = 42')
    apply_migration(MakeCourseTenantRequired)
    connection.execute("INSERT INTO categories (course_id, name, tenant_id) VALUES (10, '設定済み', 84)")

    apply_migration(EnforceCategoryTenantAfterCourses)

    expect(tenant_ids('categories')).to eq([42, 84])
    expect(nullable?(:categories)).to be(false)
  end

  it '未所属コースと複数テナントがある場合はカテゴリーの補完・必須化より前に停止する' do
    connection.execute('INSERT INTO tenants (id) VALUES (42), (84)')
    prepare_existing_records
    apply_migration(AddTenantToCategories)
    apply_migration(MakeCategoryTenantRequired)
    apply_migration(AddTenantToCourses)

    expect {
      apply_migration(MakeCourseTenantRequired)
      apply_migration(EnforceCategoryTenantAfterCourses)
    }.to raise_error(RuntimeError, '複数テナントがあります。courses.tenant_id の割り当てを決めてから実行してください')

    expect(tenant_ids('courses')).to eq([nil])
    expect(tenant_ids('categories')).to eq([nil])
    expect(nullable?(:courses)).to be(true)
    expect(nullable?(:categories)).to be(true)
  end

  it 'コースもカテゴリーもテナントもないDBでは番号順に必須化できる' do
    [AddTenantToCategories, MakeCategoryTenantRequired, AddTenantToCourses,
     MakeCourseTenantRequired, EnforceCategoryTenantAfterCourses].each { |migration_class| apply_migration(migration_class) }

    expect(tenant_ids('courses')).to eq([])
    expect(tenant_ids('categories')).to eq([])
    expect(nullable?(:courses)).to be(false)
    expect(nullable?(:categories)).to be(false)
  end

  it '後続をup・down・upしても既存データを保持し、所属のNULL制約を戻して再適用できる' do
    connection.execute('INSERT INTO tenants (id) VALUES (42)')
    prepare_existing_records
    apply_migration(AddTenantToCategories)
    apply_course_migrations
    apply_migration(EnforceCategoryTenantAfterCourses)
    original_courses = connection.select_rows('SELECT * FROM courses ORDER BY id')
    original_categories = connection.select_rows('SELECT * FROM categories ORDER BY id')
    expect(nullable?(:categories)).to be(false)

    apply_migration(EnforceCategoryTenantAfterCourses, :down)

    expect(nullable?(:categories)).to be(true)
    expect(connection.select_rows('SELECT * FROM courses ORDER BY id')).to eq(original_courses)
    expect(connection.select_rows('SELECT * FROM categories ORDER BY id')).to eq(original_categories)

    apply_migration(EnforceCategoryTenantAfterCourses)

    expect(nullable?(:categories)).to be(false)
    expect(connection.select_rows('SELECT * FROM courses ORDER BY id')).to eq(original_courses)
    expect(connection.select_rows('SELECT * FROM categories ORDER BY id')).to eq(original_categories)
  end
end
