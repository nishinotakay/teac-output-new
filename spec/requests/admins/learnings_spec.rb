require 'rails_helper'

RSpec.describe 'Admins::Learnings' do
  let(:admin) { create(:admin, confirmed_at: '2020-01-01') }
  let(:article) { create(:article, admin: admin, article_type: 'e-learning') }

  describe 'GET /admins/learnings/:id' do
    context 'ログインしている場合' do
      before(:each) do
        sign_in admin
        get admins_learning_path(article)
      end

      it '記事の画面を表示できる' do
        expect(response).to have_http_status(:ok)
        expect(response.body).to include article.title
      end

      it '読了フォームに送信先と記事の id が入っている' do
        form = Nokogiri::HTML(response.body).at_css("form[action='#{admins_learnings_path}']")
        expect(form.at_css('input[name="article_id"]')['value']).to eq article.id.to_s
      end
    end

    context 'ログインしていない場合' do
      before(:each) { get admins_learning_path(article) }

      it 'ログイン画面へリダイレクトする' do
        expect(response).to redirect_to new_admin_session_path
      end
    end
  end
end
