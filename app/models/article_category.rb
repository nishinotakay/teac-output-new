class ArticleCategory < ApplicationRecord
  belongs_to :article
  belongs_to :category

  validates :article_id, uniqueness: { scope: :category_id }

  # 保存前に、記事とカテゴリーの所属先が一致するか確認する。
  validate :article_and_category_in_same_tenant

  private

  def article_and_category_in_same_tenant
    # 記事やカテゴリーの未指定は、belongs_to側のチェックに任せる。
    return if article.nil? || category.nil?

    # 同じテナントなら、このチェックではエラーにしない。
    return if article.tenant_id == category.tenant_id

    # 所属先が違う場合はエラーを追加し、保存を拒否する。
    errors.add(:article, 'は同じテナントの記事を選んでください')
  end
end