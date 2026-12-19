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

  describe 'GET /admins/learnings' do
    let!(:e_learning_articles) { create_list(:article, 11, admin: admin, article_type: 'e-learning') } # rubocop:disable FactoryBot/ExcessiveCreateList -- 1 ページ 10 件の境目を越えるため 11 件要る

    before(:each) { sign_in admin }

    def complete!(articles)
      articles.each { |article| Learning.create!(admin_id: admin.id, learned_article_id: article.id, completed: true) }
    end

    it '10 件目を読み終えていなければ、2 ページ目の先頭（11 件目）は開けない' do
      complete!(e_learning_articles.first(9))
      get admins_learnings_path(page: 2)

      expect(response.body).not_to include admins_learning_path(id: e_learning_articles.last.id)
      expect(response.body).to include 'disabled>記事を読む'
    end

    it '10 件目まで読み終えていれば、2 ページ目の先頭（11 件目）を開ける' do
      complete!(e_learning_articles.first(10))
      get admins_learnings_path(page: 2)

      expect(response.body).to include admins_learning_path(id: e_learning_articles.last.id)
    end
  end
end
