class Category < ApplicationRecord
  belongs_to :course
  belongs_to :tenant

  scope :in_current_tenant, -> {
    Current.tenant ? where(tenant: Current.tenant) : all
  }

  default_scope { in_current_tenant }

  has_many :article_categories, dependent: :restrict_with_error
  has_many :articles, through: :article_categories

  before_validation :strip_name
  # 新規作成時、入力内容の検証より前に親コースから所属先を設定する。
  before_validation :set_tenant_from_course, on: :create

  validates :name,
          presence: true,
          length: { maximum: 255 },
          uniqueness: { scope: :course_id }

  private

  def strip_name
    self.name = name.strip if name
  end

  def set_tenant_from_course
    # 所属先が未設定の場合だけ、親コースの所属先を使う。
    self.tenant ||= course&.tenant
  end
end
