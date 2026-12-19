require 'rails_helper'

RSpec.describe 'Api::V1::Admin::Inquiries' do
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
  let(:teacher) { create(:admin, tenant: tenant) }
  let(:student) { create(:user, tenant: tenant, name: '山田太郎') }
  let(:inquiry) { create(:inquiry, user: student) }
  let(:other_tenant_inquiry) { create(:inquiry) }

  describe 'GET /api/v1/admin/inquiries' do
    it '未ログインなら 401 を返す' do
      get '/api/v1/admin/inquiries'

      expect(response).to have_http_status(:unauthorized)
    end

    it '受講生のトークンなら 401 を返す' do
      get '/api/v1/admin/inquiries', headers: user_auth_headers(student)

      expect(response).to have_http_status(:unauthorized)
    end

    it '同じテナントの問い合わせだけを、最終メッセージ日時の新しい順に返す' do
      older_inquiry = create(:inquiry, user: student, last_message_at: 2.days.ago)
      newer_inquiry = create(:inquiry, user: student, last_message_at: 1.hour.ago)
      other_tenant_inquiry

      get '/api/v1/admin/inquiries', headers: admin_auth_headers(teacher)

      expect(response).to have_http_status(:ok)
      expect(response_json['inquiries'].pluck('id')).to eq [newer_inquiry.id.to_s, older_inquiry.id.to_s]
    end

    it '受講生の情報と、講師が最後に開いた後に受講生から届いた未読の件数を付けて返す' do
      inquiry.update_column(:admin_read_at, 1.minute.ago)
      create(:inquiry_message, inquiry: inquiry, sender: student)
      create(:inquiry_message, inquiry: inquiry, sender: teacher)

      get '/api/v1/admin/inquiries', headers: admin_auth_headers(teacher)

      expect(response_json['inquiries'].first).to include(
        'id'          => inquiry.id.to_s,
        'status'      => 'in_progress',
        'unreadCount' => 1,
        'user'        => { 'id' => student.id.to_s, 'name' => '山田太郎', 'email' => student.email }
      )
    end

    it '講師がまだ誰も開いていない問い合わせは、最初の内容を未読 1 件として数える' do
      inquiry

      get '/api/v1/admin/inquiries', headers: admin_auth_headers(teacher)
      expect(response_json['inquiries'].first['unreadCount']).to eq 1

      patch "/api/v1/admin/inquiries/#{inquiry.id}/read", headers: admin_auth_headers(teacher)
      get '/api/v1/admin/inquiries', headers: admin_auth_headers(teacher)
      expect(response_json['inquiries'].first['unreadCount']).to eq 0
    end

    it '非表示の問い合わせは、include_hidden=true のときだけ返す' do
      hidden_inquiry = create(:inquiry, user: student, hidden: true)

      get '/api/v1/admin/inquiries', headers: admin_auth_headers(teacher)
      expect(response_json['inquiries'].pluck('id')).not_to include hidden_inquiry.id.to_s

      get '/api/v1/admin/inquiries', params: { include_hidden: 'true' }, headers: admin_auth_headers(teacher)
      expect(response_json['inquiries'].pluck('id')).to include hidden_inquiry.id.to_s
    end

    it '受講生名の部分一致・期間・ステータスで絞り込める' do
      matched_inquiry = create(:inquiry, user: student, created_at: Time.zone.parse('2026-12-01 23:30'))
      create(:inquiry, user: student, created_at: Time.zone.parse('2026-12-02 00:30'))
      create(:inquiry, user: create(:user, tenant: tenant, name: '佐藤花子'), created_at: Time.zone.parse('2026-12-01 12:00'))
      create(:inquiry, user: student, created_at: Time.zone.parse('2026-12-01 10:00'), status: :closed)

      filter_params = { name: '山田', from: '2026-12-01', to: '2026-12-01', status: 'unanswered' }
      get '/api/v1/admin/inquiries', params: filter_params, headers: admin_auth_headers(teacher)

      expect(response_json['inquiries'].pluck('id')).to eq [matched_inquiry.id.to_s]
    end

    it '日付の形が違えば 400 を返す' do
      get '/api/v1/admin/inquiries', params: { from: '2026/12/01' }, headers: admin_auth_headers(teacher)

      expect(response).to have_http_status(:bad_request)
    end

    it 'ステータスが 3 つの値以外なら 400 を返す' do
      get '/api/v1/admin/inquiries', params: { status: 'done' }, headers: admin_auth_headers(teacher)

      expect(response).to have_http_status(:bad_request)
    end
  end

  describe 'GET /api/v1/admin/inquiries/:id' do
    it '同じテナントの問い合わせなら 200 を返す' do
      get "/api/v1/admin/inquiries/#{inquiry.id}", headers: admin_auth_headers(teacher)

      expect(response).to have_http_status(:ok)
      expect(response_json['inquiry']['id']).to eq inquiry.id.to_s
    end

    it '他テナントの問い合わせなら 404 を返す' do
      get "/api/v1/admin/inquiries/#{other_tenant_inquiry.id}", headers: admin_auth_headers(teacher)

      expect(response).to have_http_status(:not_found)
    end
  end

  describe 'PATCH /api/v1/admin/inquiries/:id' do
    it 'ステータスを変えて 200 を返す' do
      patch "/api/v1/admin/inquiries/#{inquiry.id}", params: { status: 'closed' }, headers: admin_auth_headers(teacher)

      expect(response).to have_http_status(:ok)
      expect(inquiry.reload).to be_closed
    end

    it '非表示にして 200 を返し、ステータスは変えない' do
      patch "/api/v1/admin/inquiries/#{inquiry.id}", params: { hidden: true }, headers: admin_auth_headers(teacher)

      expect(response).to have_http_status(:ok)
      expect(inquiry.reload).to have_attributes(hidden: true, status: 'unanswered')
    end

    it 'ステータスが 3 つの値以外なら 422 を返し、変えない' do
      patch "/api/v1/admin/inquiries/#{inquiry.id}", params: { status: 'done' }, headers: admin_auth_headers(teacher)

      expect(response).to have_http_status(:unprocessable_content)
      expect(inquiry.reload).to be_unanswered
    end

    it '非表示が true・false 以外なら 422 を返し、変えない' do
      patch "/api/v1/admin/inquiries/#{inquiry.id}", params: { hidden: 'abc' }, headers: admin_auth_headers(teacher)

      expect(response).to have_http_status(:unprocessable_content)
      expect(inquiry.reload.hidden).to be false
    end

    it '件名や内容は送っても変わらない' do
      patch "/api/v1/admin/inquiries/#{inquiry.id}", params: { subject: '書き換え' }, headers: admin_auth_headers(teacher)

      expect(inquiry.reload.subject).not_to eq '書き換え'
    end

    it '他テナントの問い合わせなら 404 を返し、変えない' do
      patch "/api/v1/admin/inquiries/#{other_tenant_inquiry.id}", params: { status: 'closed' }, headers: admin_auth_headers(teacher)

      expect(response).to have_http_status(:not_found)
      expect(other_tenant_inquiry.reload).to be_unanswered
    end
  end

  describe 'PATCH /api/v1/admin/inquiries/:id/read' do
    it '204 を返し、講師の既読日時を入れる' do
      patch "/api/v1/admin/inquiries/#{inquiry.id}/read", headers: admin_auth_headers(teacher)

      expect(response).to have_http_status(:no_content)
      expect(inquiry.reload.admin_read_at).to be_present
    end

    it '他テナントの問い合わせなら 404 を返し、既読日時は変わらない' do
      patch "/api/v1/admin/inquiries/#{other_tenant_inquiry.id}/read", headers: admin_auth_headers(teacher)

      expect(response).to have_http_status(:not_found)
      expect(other_tenant_inquiry.reload.admin_read_at).to be_nil
    end
  end
end
