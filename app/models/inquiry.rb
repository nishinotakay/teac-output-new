class Inquiry < ApplicationRecord
  belongs_to :user
  belongs_to :tenant
  has_many :inquiry_messages, dependent: :destroy

  enum :status, { unanswered: 0, in_progress: 1, closed: 2 }

  scope :in_current_tenant, -> { Current.tenant ? where(tenant: Current.tenant) : all }
  default_scope { in_current_tenant }

  scope :student_name_like, lambda { |keyword|
    joins(:user).where('users.name LIKE ?', "%#{sanitize_sql_like(keyword)}%") if keyword.present?
  }
  scope :created_on_or_after,  ->(date) { where('inquiries.created_at >= ?', date.beginning_of_day) if date }
  scope :created_on_or_before, ->(date) { where('inquiries.created_at <= ?', date.end_of_day) if date }

  before_validation :fill_defaults, on: :create

  validates :subject, presence: true
  validates :content, presence: true
  # 上限を超える既存データがあっても、非表示の切り替えなど件名・本文以外の更新は通す
  validates :subject, length: { maximum: 80 }, if: :subject_changed?
  validates :content, length: { maximum: 800 }, if: :content_changed?

  def self.sort_and_filter(params)
    order = {
      created_at: params[:ord_created_at],
    }
    filter = {
      user_name: params[:flt_user_name],
      hidden: params[:flt_hidden],
      start: params[:flt_start],
      finish: params[:flt_finish]
    }
    
    sort_and_filter = {order: order, filter: filter}
    return sort_and_filter
  end
  
  def self.hidden_params(sort_and_filter)
    if sort_and_filter [:filter][:hidden] == "1"
      inquiries = where(hidden: false)
    elsif sort_and_filter [:filter][:hidden] == "2"
      hidden = where(hidden: true)
    elsif sort_and_filter [:filter][:hidden] == "3"
      both = where(hidden: [true, false])
    else
      inquiries = where(hidden: false)
    end
    [inquiries, hidden, both]
  end

  def self.inquiry_filter(inquiry_filter, sort_and_filter)
    if sort_and_filter[:filter][:user_name].present?
      inquiry_filter = inquiry_filter.joins(:user).where("users.name LIKE ?", "%#{sort_and_filter[:filter][:user_name]}%")
    end
    if sort_and_filter[:filter][:start].present? || sort_and_filter [:filter][:finish].present?
      start = Time.zone.parse(sort_and_filter[:filter][:start].presence || '2022-01-01').beginning_of_day
      finish = Time.zone.parse(sort_and_filter[:filter][:finish].presence || Date.current.to_s).end_of_day
      inquiry_filter = inquiry_filter.where('inquiries.created_at BETWEEN ? AND ?', start, finish)
    end  
    return inquiry_filter
  end

  private

  def fill_defaults
    self.tenant ||= user&.tenant
    self.last_message_at ||= Time.current
  end
end
