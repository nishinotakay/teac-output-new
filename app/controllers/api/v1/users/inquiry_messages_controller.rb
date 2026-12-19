class Api::V1::Users::InquiryMessagesController < Api::V1::BaseController
  before_action :authenticate_user!
  before_action :set_inquiry

  # GET /api/v1/inquiries/:inquiry_id/messages
  def index
    messages = @inquiry.inquiry_messages.preload(:sender).order(:id)
    messages = messages.where('inquiry_messages.id > ?', params[:after_id].to_i) if params[:after_id].present?

    render json: { messages: messages.map { |message| message_json(message) } }
  end

  # POST /api/v1/inquiries/:inquiry_id/messages
  def create
    message = @inquiry.inquiry_messages.build(sender: @current_user, content: params[:content])
    if message.save
      render json: { message: message_json(message) }, status: :created
    else
      render json: { errors: message.errors.full_messages }, status: :unprocessable_content
    end
  end

  private

  # 他人の問い合わせは存在を知らせないため 404 にする
  def set_inquiry
    @inquiry = @current_user.inquiries.find_by(id: params[:inquiry_id])
    render_not_found('問い合わせ') unless @inquiry
  end

  def message_json(message)
    {
      id:        message.id.to_s,
      content:   message.content,
      createdAt: message.created_at.iso8601,
      isMine:    message.sender == @current_user,
      sender:    { type: message.sender_type.downcase, id: message.sender_id.to_s, name: message.sender_name }
    }
  end
end
