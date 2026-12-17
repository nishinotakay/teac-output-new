require 'rails_helper'

RSpec.describe 'Users::Learnings' do
  let(:user) { create(:user, :a, confirmed_at: '2020-01-01') }
  let(:article) { create(:article, user: user, article_type: 'e-learning') }

  describe 'GET /users/learnings/:id' do
    context 'ログインしている場合' do
      before(:each) do
        sign_in user
        get users_learning_path(article)
      end

      it '記事の画面を表示できる' do
        expect(response).to have_http_status(:ok)
        expect(response.body).to include article.title
      end

      it '読了フォームに送信先と記事の id が入っている' do
        form = Nokogiri::HTML(response.body).at_css("form[action='#{users_learnings_path}']")
        expect(form.at_css('input[name="article_id"]')['value']).to eq article.id.to_s
      end
    end

    context 'ログインしていない場合' do
      before(:each) { get users_learning_path(article) }

      it 'ログイン画面へリダイレクトする' do
        expect(response).to redirect_to new_user_session_path
      end
    end
  end
end
