class InquiryMessage < ApplicationRecord
  DELETED_TEACHER_NAME = '削除された講師'.freeze

  belongs_to :inquiry
  belongs_to :sender, polymorphic: true

  validates :content, presence: true, length: { maximum: 800 }
  validate :sender_must_be_allowed

  after_create :update_inquiry_after_message

  # 講師は削除されても発言が残るため、送信者が見つからないときは固定の名前を返す
  def sender_name
    sender&.name || DELETED_TEACHER_NAME
  end

  private

  def sender_must_be_allowed
    return if inquiry.nil? || sender.nil?

    errors.add(:sender, :invalid) unless sender_can_post?
  end

  def sender_can_post?
    case sender
    when User then sender.id == inquiry.user_id
    when Admin then sender.tenant_id == inquiry.tenant_id
    else false
    end
  end

  def update_inquiry_after_message
    inquiry.update!(last_message_at: created_at, status: status_after_message)
  end

  def status_after_message
    return :in_progress if sender.kind_of?(Admin) && inquiry.unanswered?
    return :in_progress if sender.kind_of?(User) && inquiry.closed?

    inquiry.status
  end
end
