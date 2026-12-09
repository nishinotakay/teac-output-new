require 'rails_helper'

RSpec.describe Category, type: :model do
  around do |example|
    Current.reset
    example.run
  ensure
    Current.reset
  end

  it 'カテゴリーをDBに保存して読み直せる' do
    tenant = Tenant.create!(name: 'テストテナント')
    course = tenant.courses.create!(name: 'テストコース')

    category = course.categories.create!(
      name: '基本文法',
      tenant: tenant
    )

    saved_category = Category.find(category.id)

    expect(saved_category.name).to eq('基本文法')
    expect(saved_category.course_id).to eq(course.id)
    expect(saved_category.tenant_id).to eq(tenant.id)
  end
  describe '新規作成時の所属設定' do
    let(:tenant) { create(:tenant) }
    let(:course) { create(:course, tenant: tenant) }

    it '所属先を指定しなければ親コースの所属先を設定して保存する' do
      category = course.categories.create!(name: '所属の自動設定')

      expect(category.reload.tenant_id).to eq(tenant.id)
    end

    it '所属先が指定されている場合は親コースの所属先で上書きしない' do
      assigned_tenant = create(:tenant)
      category = course.categories.create!(name: '所属の指定', tenant: assigned_tenant)

      expect(category.reload.tenant_id).to eq(assigned_tenant.id)
    end
  end

  describe '日本語の項目名' do
    it 'カテゴリーとコースのエラー用項目名を日本語にする' do
      I18n.with_locale(:ja) do
        expect(Category.human_attribute_name(:name)).to eq('カテゴリー名')
        expect(Category.human_attribute_name(:article_categories)).to eq('記事の紐付け')
        expect(Course.human_attribute_name(:categories)).to eq('カテゴリー')
      end
    end
  end

  describe '所属コースの検証（T02）' do
    let(:tenant) { create(:tenant) }

    it 'コース未指定では保存せず、所属コースのエラーを返す' do
      category = build(:category, name: '基本文法', tenant: tenant, course: nil)

      expect { expect(category.save).to eq(false) }.not_to change(Category, :count)
      expect(category.errors[:course]).not_to be_empty
    end

    it '存在しないコースIDでは保存せず、所属コースのエラーを返す' do
      nonexistent_course_id = Course.unscoped.maximum(:id).to_i + 1
      category = build(:category, name: '基本文法', tenant: tenant, course: nil,
                        course_id: nonexistent_course_id)

      expect { expect(category.save).to eq(false) }.not_to change(Category, :count)
      expect(category.errors[:course]).not_to be_empty
    end
  end

  describe 'カテゴリー名の検証' do
    let(:tenant) { create(:tenant) }
    let(:course) { create(:course, tenant: tenant) }
    subject(:category) { build(:category, course: course, tenant: tenant, name: category_name) }

    [nil, '', '   ', 'あ' * 256].each do |invalid_name|
      context "名前が#{invalid_name&.length == 256 ? '256文字' : invalid_name.inspect}の場合" do
        let(:category_name) { invalid_name }

        it '保存せず、名前のエラーを返す' do
          expect { expect(category.save).to eq(false) }.not_to change(Category, :count)
          expect(category.errors[:name]).not_to be_empty
        end
      end
    end

    context '名前が255文字の場合' do
      let(:category_name) { 'あ' * 255 }

      it '保存して読み直せる' do
        category.save!
        expect(category.reload.name).to eq(category_name)
      end
    end

    context '名前の前後に空白がある場合' do
      let(:category_name) { '  基本文法  ' }

      it '前後の空白を除去して保存する' do
        category.save!
        expect(category.reload.name).to eq('基本文法')
      end
    end
  end

  describe '同一コース内のカテゴリー名の重複' do
    let(:tenant) { create(:tenant) }
    let(:course) { create(:course, tenant: tenant) }
    let!(:existing_category) { create(:category, course: course, tenant: tenant, name: '基本文法') }

    it '同一コースの同名カテゴリーは作成しない' do
      duplicate_category = build(:category, course: course, tenant: tenant, name: '基本文法')

      expect { expect(duplicate_category.save).to eq(false) }.not_to change(Category, :count)
      expect(duplicate_category.errors.details[:name]).to include(error: :taken, value: '基本文法')
    end

    it '前後空白を除去した結果が同名になる場合も作成しない' do
      duplicate_category = build(:category, course: course, tenant: tenant, name: '  基本文法  ')

      expect { expect(duplicate_category.save).to eq(false) }.not_to change(Category, :count)
      expect(duplicate_category.errors.details[:name]).to include(error: :taken, value: '基本文法')
    end

    it '同一コースで既存の名前への変更を拒否し、保存済みの名前を保持する' do
      category = create(:category, course: course, tenant: tenant, name: '応用文法')

      expect(category.update(name: '基本文法')).to eq(false)
      expect(category.errors.details[:name]).to include(error: :taken, value: '基本文法')
      expect(category.reload.name).to eq('応用文法')
    end

    it '同じテナントでも別コースなら同名カテゴリーを保存できる' do
      other_course = create(:course, tenant: tenant)
      category = build(:category, course: other_course, tenant: tenant, name: '基本文法')

      expect { category.save! }.to change(Category, :count).by(1)
      expect(category.reload).to have_attributes(name: '基本文法', course_id: other_course.id)
    end
  end

  describe 'DBによるカテゴリー名の重複防止' do
    let(:tenant) { create(:tenant) }
    let(:course) { create(:course, tenant: tenant) }

    before do
      create(:category, course: course, tenant: tenant, name: '基本文法')
    end

    it '検証を省略しても同一コースの同名カテゴリーをDBが拒否する' do
      duplicate_category = build(
        :category,
        course: course,
        tenant: tenant,
        name: '基本文法'
      )

      expect {
        duplicate_category.save!(validate: false)
      }.to raise_error(ActiveRecord::RecordNotUnique)
    end

    it '別コースなら同名カテゴリーをDBに保存できる' do
      another_course = create(:course, tenant: tenant)
      category = build(
        :category,
        course: another_course,
        tenant: tenant,
        name: '基本文法'
      )

      category.save!(validate: false)

      expect(category.reload.name).to eq('基本文法')
      expect(category.course_id).to eq(another_course.id)
    end
  end
end
