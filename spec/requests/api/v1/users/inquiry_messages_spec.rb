require 'rails_helper'

RSpec.describe 'Api::V1::Users::InquiryMessages' do
  def user_auth_headers(user)
    { 'Authorization' => "Bearer #{JwtHelper.encode(id: user.id, role: 'user')}" }
  end

  def response_json
    JSON.parse(response.body)
  end

  let(:student) { create(:user, name: '山田太郎') }
  let(:teacher) { create(:admin, tenant: student.tenant, name: '講師花子') }
  let(:classmate) { create(:user, tenant: student.tenant) }
  let(:inquiry) { create(:inquiry, user: student) }
  let(:classmate_inquiry) { create(:inquiry, user: classmate) }

  describe 'GET /api/v1/inquiries/:inquiry_id/messages' do
    it '未ログインなら 401 を返す' do
      get "/api/v1/inquiries/#{inquiry.id}/messages"

      expect(response).to have_http_status(:unauthorized)
    end

    it 'メッセージを古い順に返し、送信者と自分の発言かどうかを付ける' do
      student_message = create(:inquiry_message, inquiry: inquiry, sender: student)
      teacher_message = create(:inquiry_message, inquiry: inquiry, sender: teacher)

      get "/api/v1/inquiries/#{inquiry.id}/messages", headers: user_auth_headers(student)

      expect(response).to have_http_status(:ok)
      student_sender = { 'type' => 'user', 'id' => student.id.to_s, 'name' => '山田太郎' }
      teacher_sender = { 'type' => 'admin', 'id' => teacher.id.to_s, 'name' => '講師花子' }
      expect(response_json['messages']).to match [
        include('id' => student_message.id.to_s, 'isMine' => true, 'sender' => student_sender),
        include('id' => teacher_message.id.to_s, 'isMine' => false, 'sender' => teacher_sender)
      ]
    end

    it '返信した講師が削除されていても 200 を返し、送信者名を「削除された講師」にする' do
      create(:inquiry_message, inquiry: inquiry, sender: teacher)
      teacher.destroy!

      get "/api/v1/inquiries/#{inquiry.id}/messages", headers: user_auth_headers(student)

      expect(response).to have_http_status(:ok)
      expect(response_json['messages'].first['sender']).to include('type' => 'admin', 'name' => '削除された講師')
    end

    it 'after_id を付けると、それより新しいメッセージだけを返す' do
      first_message = create(:inquiry_message, inquiry: inquiry, sender: student)
      second_message = create(:inquiry_message, inquiry: inquiry, sender: teacher)

      get "/api/v1/inquiries/#{inquiry.id}/messages", params: { after_id: first_message.id }, headers: user_auth_headers(student)

      expect(response_json['messages'].pluck('id')).to eq [second_message.id.to_s]
    end

    it '他人の問い合わせなら 404 を返す' do
      get "/api/v1/inquiries/#{classmate_inquiry.id}/messages", headers: user_auth_headers(student)

      expect(response).to have_http_status(:not_found)
    end
  end

  describe 'POST /api/v1/inquiries/:inquiry_id/messages' do
    it '201 と送ったメッセージを返す' do
      post "/api/v1/inquiries/#{inquiry.id}/messages", params: { content: '追加の質問です' }, headers: user_auth_headers(student)

      expect(response).to have_http_status(:created)
      expect(response_json['message']).to include('content' => '追加の質問です', 'isMine' => true)
    end

    it '送信者を講師に見せかけて送っても、ログイン中の本人として保存する' do
      spoofed_params = { content: 'なりすまし', sender_type: 'Admin', sender_id: teacher.id }
      post "/api/v1/inquiries/#{inquiry.id}/messages", params: spoofed_params, headers: user_auth_headers(student)

      expect(InquiryMessage.last.sender).to eq student
    end

    it '空白だけなら 422 と errors を返し、保存しない' do
      expect {
        post "/api/v1/inquiries/#{inquiry.id}/messages", params: { content: '   ' }, headers: user_auth_headers(student)
      }.not_to change(InquiryMessage, :count)

      expect(response).to have_http_status(:unprocessable_content)
      expect(response_json['errors']).to include 'メッセージを入力してください'
    end

    it '他人の問い合わせなら 404 を返し、保存しない' do
      expect {
        post "/api/v1/inquiries/#{classmate_inquiry.id}/messages", params: { content: '送信' }, headers: user_auth_headers(student)
      }.not_to change(InquiryMessage, :count)

      expect(response).to have_http_status(:not_found)
    end
  end
end
