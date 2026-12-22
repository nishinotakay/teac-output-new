class Api::V1::Admin::InquiriesController < Api::V1::BaseController
  include IsoDateParams

  class InvalidFilterParam < ArgumentError; end

  INVALID_STATUS_MESSAGE = 'status は unanswered・in_progress・closed のどれかで指定してください'.freeze
  INVALID_HIDDEN_MESSAGE = 'hidden は true か false で指定してください'.freeze

  before_action :authenticate_admin!
  before_action :set_inquiry, only: %i[show update read]

  rescue_from IsoDateParams::InvalidIsoDateParam, InvalidFilterParam do |error|
    render_bad_request(error.message)
  end

  # GET /api/v1/admin/inquiries
  def index
    inquiries = filtered_inquiries
    unread_counts = unread_counts_for(inquiries.map(&:id))
    render json: { inquiries: inquiries.map { |inquiry| inquiry_json(inquiry, unread_counts[inquiry.id]) } }
  end

  # GET /api/v1/admin/inquiries/:id
  def show
    render_inquiry
  end

  # PATCH /api/v1/admin/inquiries/:id
  def update
    return render json: { errors: [INVALID_STATUS_MESSAGE] }, status: :unprocessable_content unless status_param_valid?
    return render json: { errors: [INVALID_HIDDEN_MESSAGE] }, status: :unprocessable_content unless hidden_param_valid?

    if @inquiry.update(params.permit(:status, :hidden))
      render_inquiry
    else
      render json: { errors: @inquiry.errors.full_messages }, status: :unprocessable_content
    end
  end

  # PATCH /api/v1/admin/inquiries/:id/read
  def read
    @inquiry.touch(:admin_read_at)
    head :no_content
  end

  private

  def tenant_inquiries
    Inquiry.where(tenant_id: @current_admin.tenant_id)
  end

  # 他テナントの問い合わせは存在を知らせないため 404 にする
  def set_inquiry
    @inquiry = tenant_inquiries.find_by(id: params[:id])
    render_not_found('問い合わせ') unless @inquiry
  end

  def filtered_inquiries
    inquiries = tenant_inquiries.preload(:user)
      .student_name_like(string_filter_param(:name))
      .created_on_or_after(iso_date_param(:from))
      .created_on_or_before(iso_date_param(:to))
      .order(last_message_at: :desc, id: :desc)
    inquiries = inquiries.where(status: status_filter_param) if params[:status].present?
    inquiries = inquiries.where(hidden: false) unless params[:include_hidden] == 'true'
    inquiries
  end

  def string_filter_param(key)
    value = params[key]
    return nil if value.blank?
    raise InvalidFilterParam, "#{key} は文字列で指定してください" unless value.kind_of?(String)

    value
  end

  def status_filter_param
    raise InvalidFilterParam, INVALID_STATUS_MESSAGE unless status_param_valid?

    params[:status]
  end

  def status_param_valid?
    params[:status].nil? || Inquiry.statuses.key?(params[:status])
  end

  def hidden_param_valid?
    params[:hidden].nil? || %w[true false].include?(params[:hidden].to_s)
  end

  def render_inquiry
    unread_counts = unread_counts_for([@inquiry.id])
    render json: { inquiry: inquiry_json(@inquiry, unread_counts[@inquiry.id]) }
  end

  def unread_counts_for(inquiry_ids)
    InquiryMessage.joins(:inquiry)
      .where(inquiry_id: inquiry_ids, sender_type: 'User')
      .where('inquiries.admin_read_at IS NULL OR inquiry_messages.created_at > inquiries.admin_read_at')
      .group(:inquiry_id)
      .count
  end

  # 最初の内容は inquiry_messages に無いため、講師がまだ誰も開いていなければ未読 1 件として数える
  def opening_unread_count(inquiry)
    inquiry.admin_read_at.nil? ? 1 : 0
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
      unreadCount:   unread_count.to_i + opening_unread_count(inquiry),
      createdAt:     inquiry.created_at.iso8601,
      user:          { id: inquiry.user.id.to_s, name: inquiry.user.name, email: inquiry.user.email }
    }
  end
end
