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

  describe 'GET /users/learnings' do
    let!(:e_learning_articles) { create_list(:article, 11, user: user, article_type: 'e-learning') } # rubocop:disable FactoryBot/ExcessiveCreateList -- 1 ページ 10 件の境目を越えるため 11 件要る

    before(:each) { sign_in user }

    def complete!(articles)
      articles.each { |article| Learning.create!(learner_id: user.id, learned_article_id: article.id, completed: true) }
    end

    it '10 件目を読み終えていなければ、2 ページ目の先頭（11 件目）は開けない' do
      complete!(e_learning_articles.first(9))
      get users_learnings_path(page: 2)

      expect(response.body).not_to include users_learning_path(id: e_learning_articles.last.id)
      expect(response.body).to include 'disabled>記事を読む'
    end

    it '10 件目まで読み終えていれば、2 ページ目の先頭（11 件目）を開ける' do
      complete!(e_learning_articles.first(10))
      get users_learnings_path(page: 2)

      expect(response.body).to include users_learning_path(id: e_learning_articles.last.id)
    end

    it '読み終えた記事に「完了」、まだの記事に「未完了」が出る' do
      complete!(e_learning_articles.first(1))
      get users_learnings_path

      document = Nokogiri::HTML(response.body)
      expect(document.css('.learning-status-completed').size).to eq 1
      expect(document.css('.learning-status-incomplete').size).to eq 9
    end
  end
end
