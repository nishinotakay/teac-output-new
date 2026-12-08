class InquiryMessage < ApplicationRecord
  belongs_to :inquiry
  belongs_to :sender, polymorphic: true

  validates :content, presence: true, length: { maximum: 800 }
  validate :sender_must_be_allowed

  after_create :update_inquiry_after_message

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
