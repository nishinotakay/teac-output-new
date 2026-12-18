class ArticleCategory < ApplicationRecord
  belongs_to :article
  belongs_to :category

  validates :article_id, uniqueness: { scope: :category_id }

  validate :article_and_category_in_same_tenant

  private

  def article_and_category_in_same_tenant
    return if article.nil? || category.nil?

    return if article.tenant_id == category.tenant_id

    errors.add(:article, 'は同じテナントの記事を選んでください')
  end
end
