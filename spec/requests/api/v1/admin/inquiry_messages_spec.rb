require 'rails_helper'

RSpec.describe 'Api::V1::Admin::InquiryMessages' do
  def admin_auth_headers(admin)
    { 'Authorization' => "Bearer #{JwtHelper.encode(id: admin.id, role: 'admin')}" }
  end

  def user_auth_headers(user)
    { 'Authorization' => "Bearer #{JwtHelper.encode(id: user.id, role: 'user')}" }
  end

  def response_json
    JSON.parse(response.body)
  end

  let(:tenant) { create(:tenant) }
  let(:teacher) { create(:admin, tenant: tenant, name: '講師花子') }
  let(:other_teacher) { create(:admin, tenant: tenant, name: '講師次郎') }
  let(:student) { create(:user, tenant: tenant, name: '山田太郎') }
  let(:inquiry) { create(:inquiry, user: student) }
  let(:other_tenant_inquiry) { create(:inquiry) }

  describe 'GET /api/v1/admin/inquiries/:inquiry_id/messages' do
    it '未ログインなら 401 を返す' do
      get "/api/v1/admin/inquiries/#{inquiry.id}/messages"

      expect(response).to have_http_status(:unauthorized)
    end

    it '受講生のトークンなら 401 を返す' do
      get "/api/v1/admin/inquiries/#{inquiry.id}/messages", headers: user_auth_headers(student)

      expect(response).to have_http_status(:unauthorized)
    end

    it 'メッセージを古い順に返し、自分の発言だけ isMine を true にする' do
      student_message = create(:inquiry_message, inquiry: inquiry, sender: student)
      teacher_message = create(:inquiry_message, inquiry: inquiry, sender: teacher)
      other_teacher_message = create(:inquiry_message, inquiry: inquiry, sender: other_teacher)

      get "/api/v1/admin/inquiries/#{inquiry.id}/messages", headers: admin_auth_headers(teacher)

      expect(response).to have_http_status(:ok)
      student_sender = { 'type' => 'user', 'id' => student.id.to_s, 'name' => '山田太郎' }
      other_teacher_sender = { 'type' => 'admin', 'id' => other_teacher.id.to_s, 'name' => '講師次郎' }
      expect(response_json['messages']).to match [
        include('id' => student_message.id.to_s, 'isMine' => false, 'sender' => student_sender),
        include('id' => teacher_message.id.to_s, 'isMine' => true),
        include('id' => other_teacher_message.id.to_s, 'isMine' => false, 'sender' => other_teacher_sender)
      ]
    end

    it '返信した講師が削除されていても 200 を返し、送信者名を「削除された講師」にする' do
      create(:inquiry_message, inquiry: inquiry, sender: other_teacher)
      other_teacher.destroy!

      get "/api/v1/admin/inquiries/#{inquiry.id}/messages", headers: admin_auth_headers(teacher)

      expect(response).to have_http_status(:ok)
      expect(response_json['messages'].first['sender']).to include('type' => 'admin', 'name' => '削除された講師')
    end

    it 'after_id を付けると、それより新しいメッセージだけを返す' do
      first_message = create(:inquiry_message, inquiry: inquiry, sender: student)
      second_message = create(:inquiry_message, inquiry: inquiry, sender: teacher)

      get "/api/v1/admin/inquiries/#{inquiry.id}/messages", params: { after_id: first_message.id }, headers: admin_auth_headers(teacher)

      expect(response_json['messages'].pluck('id')).to eq [second_message.id.to_s]
    end

    it '他テナントの問い合わせなら 404 を返す' do
      get "/api/v1/admin/inquiries/#{other_tenant_inquiry.id}/messages", headers: admin_auth_headers(teacher)

      expect(response).to have_http_status(:not_found)
    end
  end

  describe 'POST /api/v1/admin/inquiries/:inquiry_id/messages' do
    it '201 と送ったメッセージを返し、未対応の問い合わせを対応中にする' do
      post "/api/v1/admin/inquiries/#{inquiry.id}/messages", params: { content: '回答します' }, headers: admin_auth_headers(teacher)

      expect(response).to have_http_status(:created)
      expect(response_json['message']).to include('content' => '回答します', 'isMine' => true)
      expect(inquiry.reload).to be_in_progress
    end

    it '送信者を受講生に見せかけて送っても、ログイン中の講師として保存する' do
      spoofed_params = { content: 'なりすまし', sender_type: 'User', sender_id: student.id }
      post "/api/v1/admin/inquiries/#{inquiry.id}/messages", params: spoofed_params, headers: admin_auth_headers(teacher)

      expect(InquiryMessage.last.sender).to eq teacher
    end

    it '801 文字なら 422 と errors を返し、保存しない' do
      expect {
        post "/api/v1/admin/inquiries/#{inquiry.id}/messages", params: { content: 'あ' * 801 }, headers: admin_auth_headers(teacher)
      }.not_to change(InquiryMessage, :count)

      expect(response).to have_http_status(:unprocessable_content)
      expect(response_json['errors']).to include 'メッセージは800文字以内で入力してください'
    end

    it '他テナントの問い合わせなら 404 を返し、保存しない' do
      expect {
        post "/api/v1/admin/inquiries/#{other_tenant_inquiry.id}/messages", params: { content: '送信' }, headers: admin_auth_headers(teacher)
      }.not_to change(InquiryMessage, :count)

      expect(response).to have_http_status(:not_found)
      expect(other_tenant_inquiry.reload).to be_unanswered
    end
  end
end
