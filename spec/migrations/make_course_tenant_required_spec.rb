require 'rails_helper'
unless Rails.env.test? && ActiveRecord::Base.connection.current_database == 'test_db'
  raise 'Migration spec requires the test environment and the base connection to test_db'
end

require 'securerandom'
require Rails.root.join('db/migrate/20261111105955_make_course_tenant_required')

class CourseTenantMigrationDatabase < ActiveRecord::Base
  self.abstract_class = true
end

RSpec.describe MakeCourseTenantRequired do
  let(:database_name) { "category_course_migration_test_#{Process.pid}_#{SecureRandom.hex(4)}" }

  let(:connection) { CourseTenantMigrationDatabase.connection }
  let(:migration) do
    migration_instance = described_class.new
    isolated_connection = connection
    migration_instance.define_singleton_method(:connection) { isolated_connection }
    migration_instance
  end

  before(:each) do
    raise 'Migration spec requires the test environment' unless Rails.env.test?
    unless ActiveRecord::Base.connection.current_database == 'test_db'
      raise 'Migration spec requires the base connection to test_db'
    end

    database_config = ActiveRecord::Base.connection_db_config.configuration_hash
    CourseTenantMigrationDatabase.establish_connection(database_config)
    CourseTenantMigrationDatabase.connection.create_database(database_name, charset: 'utf8mb4')
    CourseTenantMigrationDatabase.establish_connection(database_config.merge(database: database_name))

    unless connection.current_database == database_name && database_name.match?(/\Acategory_course_migration_test_\d+_[0-9a-f]+\z/)
      raise 'Refusing to change tables outside the isolated migration test database'
    end

    connection.create_table(:tenants)
    connection.create_table(:courses) do |table|
      table.bigint :tenant_id, null: true
      table.string :name
      table.timestamps null: true
    end
    connection.add_foreign_key :courses, :tenants
  end

  after(:each) do
    CourseTenantMigrationDatabase.remove_connection
    puts "Isolated migration test database retained: #{database_name}" if database_name
  end

  def course_tenant_ids
    connection.select_values('SELECT tenant_id FROM courses ORDER BY id').map { |tenant_id| tenant_id&.to_i }
  end

  def tenant_id_nullable?
    connection.columns(:courses).find { |column| column.name == 'tenant_id' }.null
  end

  it '唯一のテナントへ未割り当てコースを割り当て、NOT NULLにする' do
    connection.execute('INSERT INTO tenants (id) VALUES (42)')
    connection.execute(<<~SQL)
      INSERT INTO courses (tenant_id, name, created_at, updated_at)
      VALUES (NULL, '未割り当てコース', '2026-01-02 03:04:05', '2026-02-03 04:05:06'),
             (42, '割り当て済みコース', '2026-03-04 05:06:07', '2026-04-05 06:07:08')
    SQL
    original_attributes = connection.select_rows('SELECT id, name, created_at, updated_at FROM courses ORDER BY id')

    migration.up

    expect(course_tenant_ids).to eq([42, 42])
    expect(tenant_id_nullable?).to be(false)
    expect(connection.select_rows('SELECT id, name, created_at, updated_at FROM courses ORDER BY id')).to eq(original_attributes)
    expect {
      connection.execute('INSERT INTO courses (tenant_id) VALUES (NULL)')
    }.to raise_error(ActiveRecord::NotNullViolation)
  end

  it '旧実装のNOT NULL直接適用は失敗するが、補完後なら同じデータで成功する' do
    connection.execute('INSERT INTO tenants (id) VALUES (42)')
    connection.execute('INSERT INTO courses (tenant_id) VALUES (NULL)')
    expect(connection.select_value('SELECT @@SESSION.sql_mode')).to match(/STRICT_(TRANS|ALL)_TABLES/)

    expect {
      connection.change_column_null :courses, :tenant_id, false
    }.to raise_error(ActiveRecord::StatementInvalid)
    expect(course_tenant_ids).to eq([nil])
    expect(tenant_id_nullable?).to be(true)

    migration.up

    expect(course_tenant_ids).to eq([42])
    expect(tenant_id_nullable?).to be(false)
  end

  it 'テナントがなく未割り当てコースがある場合はNOT NULL適用で失敗する' do
    connection.execute('INSERT INTO courses (tenant_id) VALUES (NULL)')

    expect { migration.up }.to raise_error(ActiveRecord::StatementInvalid)

    expect(course_tenant_ids).to eq([nil])
    expect(tenant_id_nullable?).to be(true)
  end

  it '未割り当てコースがあり複数テナントがある場合は、変更せず理由を示して止まる' do
    connection.execute('INSERT INTO tenants (id) VALUES (84), (42)')
    connection.execute('INSERT INTO courses (tenant_id) VALUES (NULL), (84)')

    expect {
      migration.up
    }.to raise_error(
      RuntimeError,
      '複数テナントがあります。courses.tenant_id の割り当てを決めてから実行してください'
    )

    expect(course_tenant_ids).to eq([nil, 84])
    expect(tenant_id_nullable?).to be(true)
  end

  it '未割り当てがなければ複数テナントでも所属を保持してNOT NULLにする' do
    connection.execute('INSERT INTO tenants (id) VALUES (42), (84)')
    connection.execute('INSERT INTO courses (tenant_id) VALUES (84), (42)')

    migration.up

    expect(course_tenant_ids).to eq([84, 42])
    expect(tenant_id_nullable?).to be(false)
  end

  it 'コースもテナントもない場合はNOT NULLにできる' do
    migration.up

    expect(course_tenant_ids).to eq([])
    expect(tenant_id_nullable?).to be(false)
  end

  it 'NOT NULL適用後に再実行しても所属を変更しない' do
    connection.execute('INSERT INTO tenants (id) VALUES (42)')
    connection.execute('INSERT INTO courses (tenant_id) VALUES (NULL)')
    migration.up

    migration.up

    expect(course_tenant_ids).to eq([42])
    expect(tenant_id_nullable?).to be(false)
  end

  it 'downは所属を残してNULLを許可し、その後upを再実行できる' do
    connection.execute('INSERT INTO tenants (id) VALUES (42)')
    connection.execute('INSERT INTO courses (tenant_id) VALUES (NULL)')
    migration.up

    migration.down

    expect(course_tenant_ids).to eq([42])
    expect(tenant_id_nullable?).to be(true)
    connection.execute('INSERT INTO courses (tenant_id) VALUES (NULL)')
    migration.up
    expect(course_tenant_ids).to eq([42, 42])
    expect(tenant_id_nullable?).to be(false)
  end
end
