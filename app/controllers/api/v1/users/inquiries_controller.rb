class Api::V1::Users::InquiriesController < Api::V1::BaseController
  before_action :authenticate_user!
  before_action :set_inquiry, only: %i[show read]

  # GET /api/v1/inquiries
  def index
    inquiries = @current_user.inquiries.order(last_message_at: :desc, id: :desc)
    unread_counts = unread_counts_for(inquiries.map(&:id))
    render json: { inquiries: inquiries.map { |inquiry| inquiry_json(inquiry, unread_counts[inquiry.id]) } }
  end

  # GET /api/v1/inquiries/:id
  def show
    unread_counts = unread_counts_for([@inquiry.id])
    render json: { inquiry: inquiry_json(@inquiry, unread_counts[@inquiry.id]) }
  end

  # POST /api/v1/inquiries
  def create
    inquiry = @current_user.inquiries.build(inquiry_params)
    if inquiry.save
      render json: { inquiry: inquiry_json(inquiry, 0) }, status: :created
    else
      render json: { errors: inquiry.errors.full_messages }, status: :unprocessable_content
    end
  end

  # PATCH /api/v1/inquiries/:id/read
  def read
    @inquiry.touch(:user_read_at)
    head :no_content
  end

  private

  # 他人の問い合わせは存在を知らせないため 404 にする
  def set_inquiry
    @inquiry = @current_user.inquiries.find_by(id: params[:id])
    render_not_found('問い合わせ') unless @inquiry
  end

  def inquiry_params
    params.permit(:subject, :content)
  end

  def unread_counts_for(inquiry_ids)
    InquiryMessage.joins(:inquiry)
      .where(inquiry_id: inquiry_ids, sender_type: 'Admin')
      .where('inquiries.user_read_at IS NULL OR inquiry_messages.created_at > inquiries.user_read_at')
      .group(:inquiry_id)
      .count
  end

  def inquiry_json(inquiry, unread_count)
    {
      id:            inquiry.id.to_s,
      subject:       inquiry.subject,
      content:       inquiry.content,
      hidden:        inquiry.hidden,
      userId:        inquiry.user_id.to_s,
      status:        inquiry.status,
      lastMessageAt: inquiry.last_message_at.iso8601,
      unreadCount:   unread_count.to_i,
      createdAt:     inquiry.created_at.iso8601
    }
  end
end
