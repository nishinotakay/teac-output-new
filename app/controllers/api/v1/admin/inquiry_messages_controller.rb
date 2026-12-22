class Api::V1::Admin::InquiryMessagesController < Api::V1::BaseController
  before_action :authenticate_admin!
  before_action :set_inquiry

  # GET /api/v1/admin/inquiries/:inquiry_id/messages
  def index
    messages = @inquiry.inquiry_messages.preload(:sender).order(:id)
    messages = messages.where('inquiry_messages.id > ?', params[:after_id].to_i) if params[:after_id].present?

    render json: { messages: messages.map { |message| message_json(message) } }
  end

  # POST /api/v1/admin/inquiries/:inquiry_id/messages
  def create
    message = @inquiry.inquiry_messages.build(sender: @current_admin, content: params[:content])
    if message.save
      render json: { message: message_json(message) }, status: :created
    else
      render json: { errors: message.errors.full_messages }, status: :unprocessable_content
    end
  end

  private

  # 他テナントの問い合わせは存在を知らせないため 404 にする
  def set_inquiry
    @inquiry = Inquiry.where(tenant_id: @current_admin.tenant_id).find_by(id: params[:inquiry_id])
    render_not_found('問い合わせ') unless @inquiry
  end

  def message_json(message)
    {
      id:        message.id.to_s,
      content:   message.content,
      createdAt: message.created_at.iso8601,
      isMine:    message.sender == @current_admin,
      sender:    { type: message.sender_type.downcase, id: message.sender_id.to_s, name: message.sender_name }
    }
  end
end
