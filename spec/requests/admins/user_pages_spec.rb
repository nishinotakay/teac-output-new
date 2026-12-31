require 'rails_helper'

RSpec.describe '管理者が受講生の投稿一覧を開く', type: :request do
  let(:admin) { create(:admin).tap(&:confirm) }
  let(:student) { create(:user, tenant: admin.tenant, confirmed_at: '2020-01-01') }

  context '管理者がログインしているとき' do
    before(:each) { sign_in admin }

    it '受講生の動画一覧を開ける' do
      get index_user_users_user_posts_path(student.id)
      expect(response).to have_http_status(:ok)
    end

    it '受講生のつぶやき一覧を開ける' do
      get index_user_users_tweet_path(id: student.id)
      expect(response).to have_http_status(:ok)
    end

    it '動画の更新に失敗するとエラーが1回だけ出る' do
      post_record = create(:post, admin: admin)
      patch admins_post_path(post_record), params: { post: { title: '', youtube_url: 'https://www.youtube.com/watch?v=AgeJhUvEezo' } }
      page_text = Nokogiri::HTML(response.body).text
      expect(page_text.scan('タイトルを入力してください').size).to eq 1
    end
  end

  context 'ログインしていないとき' do
    it '受講生の動画一覧はログイン画面に戻る' do
      get index_user_users_user_posts_path(student.id)
      expect(response).to redirect_to(new_user_session_path)
    end

    it '受講生のつぶやき一覧はログイン画面に戻る' do
      get index_user_users_tweet_path(id: student.id)
      expect(response).to redirect_to(new_user_session_path)
    end
  end
end
