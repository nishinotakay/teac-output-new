require 'rails_helper'

RSpec.describe 'Api::V1::Users::Inquiries' do
  def user_auth_headers(user)
    { 'Authorization' => "Bearer #{JwtHelper.encode(id: user.id, role: 'user')}" }
  end

  def response_json
    JSON.parse(response.body)
  end

  let(:student) { create(:user) }
  let(:teacher) { create(:admin, tenant: student.tenant) }
  let(:classmate) { create(:user, tenant: student.tenant) }

  describe 'GET /api/v1/inquiries' do
    it '未ログインなら 401 を返す' do
      get '/api/v1/inquiries'

      expect(response).to have_http_status(:unauthorized)
    end

    it '自分の問い合わせだけを、最終メッセージ日時の新しい順に返す' do
      older_inquiry = create(:inquiry, user: student, last_message_at: 2.days.ago)
      newer_inquiry = create(:inquiry, user: student, last_message_at: 1.hour.ago)
      create(:inquiry, user: classmate)

      get '/api/v1/inquiries', headers: user_auth_headers(student)

      expect(response).to have_http_status(:ok)
      expect(response_json['inquiries'].pluck('id')).to eq [newer_inquiry.id.to_s, older_inquiry.id.to_s]
    end

    it 'キーは camelCase で、id は文字列、日時は ISO 8601 で返す' do
      inquiry = create(:inquiry, user: student)

      get '/api/v1/inquiries', headers: user_auth_headers(student)

      expect(response_json['inquiries'].first).to include(
        'id'            => inquiry.id.to_s,
        'userId'        => student.id.to_s,
        'status'        => 'unanswered',
        'lastMessageAt' => inquiry.last_message_at.iso8601,
        'unreadCount'   => 0
      )
    end

    it 'unreadCount は、最後に開いた後に講師から届いたメッセージの件数になる' do
      inquiry = create(:inquiry, user: student)
      create(:inquiry_message, inquiry: inquiry, sender: teacher, created_at: 2.hours.ago)
      inquiry.update_column(:user_read_at, 1.hour.ago)
      create(:inquiry_message, inquiry: inquiry, sender: teacher)
      create(:inquiry_message, inquiry: inquiry, sender: student)

      get '/api/v1/inquiries', headers: user_auth_headers(student)

      expect(response_json['inquiries'].first['unreadCount']).to eq 1
    end
  end

  describe 'POST /api/v1/inquiries' do
    it '201 と作った問い合わせを返す' do
      post '/api/v1/inquiries', params: { subject: '件名', content: '内容' }, headers: user_auth_headers(student)

      expect(response).to have_http_status(:created)
      expect(response_json['inquiry']).to include('subject' => '件名', 'content' => '内容', 'status' => 'unanswered', 'unreadCount' => 0)
    end

    it '別人の user_id を送っても、ログイン中の本人の問い合わせとして保存する' do
      post '/api/v1/inquiries', params: { subject: '件名', content: '内容', user_id: classmate.id }, headers: user_auth_headers(student)

      expect(Inquiry.last.user).to eq student
    end

    it '件名が 81 文字なら 422 と errors を返し、保存しない' do
      expect {
        post '/api/v1/inquiries', params: { subject: 'あ' * 81, content: '内容' }, headers: user_auth_headers(student)
      }.not_to change(Inquiry, :count)

      expect(response).to have_http_status(:unprocessable_content)
      expect(response_json['errors']).to include '件名は80文字以内で入力してください'
    end
  end

  describe 'GET /api/v1/inquiries/:id' do
    it '自分の問い合わせなら 200 を返す' do
      inquiry = create(:inquiry, user: student)

      get "/api/v1/inquiries/#{inquiry.id}", headers: user_auth_headers(student)

      expect(response).to have_http_status(:ok)
      expect(response_json['inquiry']['id']).to eq inquiry.id.to_s
    end

    it '他人の問い合わせなら 404 を返す' do
      classmate_inquiry = create(:inquiry, user: classmate)

      get "/api/v1/inquiries/#{classmate_inquiry.id}", headers: user_auth_headers(student)

      expect(response).to have_http_status(:not_found)
    end
  end

  describe 'PATCH /api/v1/inquiries/:id/read' do
    it '204 を返し、既読日時を入れる' do
      inquiry = create(:inquiry, user: student)

      patch "/api/v1/inquiries/#{inquiry.id}/read", headers: user_auth_headers(student)

      expect(response).to have_http_status(:no_content)
      expect(inquiry.reload.user_read_at).to be_present
    end

    it '他人の問い合わせなら 404 を返し、既読日時は変わらない' do
      classmate_inquiry = create(:inquiry, user: classmate)

      patch "/api/v1/inquiries/#{classmate_inquiry.id}/read", headers: user_auth_headers(student)

      expect(response).to have_http_status(:not_found)
      expect(classmate_inquiry.reload.user_read_at).to be_nil
    end
  end
end
