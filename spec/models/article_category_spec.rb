require 'rails_helper'

RSpec.describe ArticleCategory, type: :model do
  around do |example|
    Current.reset
    example.run
  ensure
    Current.reset
  end

  let!(:tenant) { create(:tenant) }
  let!(:admin) { create(:admin, tenant: tenant) }
  let!(:course) { create(:course, tenant: tenant) }
  let!(:category) { create(:category, course: course, tenant: tenant) }
  let!(:article) { create(:article, admin: admin, tenant: tenant, article_type: 'e-learning') }

  it '同じテナントの記事とカテゴリーは保存できる' do
    link = described_class.new(article: article, category: category)

    expect { link.save! }.to change(described_class, :count).by(1)
    expect(link.reload).to have_attributes(article_id: article.id, category_id: category.id)
  end

  it 'Current.tenantが未設定でも別テナントの記事は紐付けを保存しない' do
    other_tenant = create(:tenant)
    other_admin = create(:admin, tenant: other_tenant)
    other_article = create(:article, admin: other_admin, tenant: other_tenant, article_type: 'e-learning')
    link = described_class.new(article: other_article, category: category)
    expect(Current.tenant).to be_nil

    expect { expect(link.save).to be(false) }.not_to change(described_class, :count)
    expect(link.errors[:article]).to include('は同じテナントの記事を選んでください')
    expect(other_article.reload.tenant_id).to eq(other_tenant.id)
    expect(category.reload.tenant_id).to eq(tenant.id)
  end

  it '同じ記事とカテゴリーの組み合わせは二重保存しない' do
    existing_link = described_class.create!(article: article, category: category)
    duplicate = described_class.new(article: article, category: category)

    expect { expect(duplicate.save).to be(false) }.not_to change(described_class, :count)
    expect(duplicate.errors.of_kind?(:article_id, :taken)).to be(true)
    expect(existing_link.reload.article_id).to eq(article.id)
  end

  it '記事が未指定なら例外を出さず関連の必須エラーで保存を拒否する' do
    link = described_class.new(article: nil, category: category)

    expect { expect(link.save).to be(false) }.not_to change(described_class, :count)
    expect(link.errors.of_kind?(:article, :blank)).to be(true)
  end

  it 'カテゴリーが未指定なら例外を出さず関連の必須エラーで保存を拒否する' do
    link = described_class.new(article: article, category: nil)

    expect { expect(link.save).to be(false) }.not_to change(described_class, :count)
    expect(link.errors.of_kind?(:category, :blank)).to be(true)
  end
end
