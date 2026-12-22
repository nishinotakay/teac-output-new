require 'rails_helper'

RSpec.describe 'Admins::Users' do
  let(:admin) { create(:admin) }
  let(:many_posts_user) { create(:user, name: '動画の多い受講生', tenant: admin.tenant) }
  let(:one_post_user) { create(:user, name: '動画の少ない受講生', tenant: admin.tenant) }

  before(:each) do
    admin.confirm
    sign_in admin
  end

  describe 'GET /admins/users（並べ替え・絞り込み）' do
    before(:each) do
      create_list(:article, 2, user: many_posts_user)
      create_list(:post, 2, user: many_posts_user)
      create_list(:tweet, 2, user: many_posts_user)
      create(:post, user: one_post_user)
    end

    it '動画投稿数の多い順で、記事・つぶやきもある受講生が消えずに先頭に並ぶこと' do
      get admins_users_path(ord_posts: 'DESC')
      expect(response.body).to include('動画の多い受講生')
      expect(response.body.index('動画の多い受講生')).to be < response.body.index('動画の少ない受講生')
    end

    it '動画投稿数 2〜2 で絞り込むと、動画が 2 件の受講生が出ること' do
      get admins_users_path(ord_id: 'ASC', flt_posts_min: 2, flt_posts_max: 2)
      expect(response.body).to include('動画の多い受講生')
      expect(response.body).not_to include('動画の少ない受講生')
    end

    it '並べ替えの向きに ASC・DESC 以外を渡しても SQL に入らないこと' do
      get admins_users_path(ord_posts: 'DESC LIMIT 1')
      expect(response).to have_http_status(:ok)
    end
  end

  describe '受講生の編集' do
    it '編集画面の URL は受講生の詳細に戻ること' do
      get "/admins/users/#{many_posts_user.id}/edit"
      expect(response).to redirect_to("/admins/users/#{many_posts_user.id}")
    end

    it '更新のルートは無いこと' do
      expect {
        patch "/admins/users/#{many_posts_user.id}"
      }.to raise_error(ActionController::RoutingError)
    end
  end

  describe 'GET /users/dash_boards（管理者が受講生の記事一覧を開く）' do
    it '受講生の記事一覧が開くこと' do
      create(:article, user: many_posts_user, title: '受講生の記事')
      get users_dash_boards_path(user_id: many_posts_user.id)
      expect(response).to have_http_status(:ok)
      expect(response.body).to include('受講生の記事')
    end

    it '一覧から受講生の記事の詳細も開くこと' do
      article = create(:article, user: many_posts_user, title: '受講生の記事')
      get users_article_path(article)
      expect(response).to have_http_status(:ok)
      expect(response.body).to include('受講生の記事')
    end

    it '管理者の記事を開いても編集・削除のボタンは出ないこと' do
      article = create(:article, admin: admin, user: nil, title: '管理者の記事', article_type: 'normal')
      get users_article_path(article)
      expect(response).to have_http_status(:ok)
      expect(response.body).not_to include('表示中の記事を削除します。')
    end

    it '他テナントの受講生の記事一覧は開かず、登録ユーザー一覧に戻ること' do
      other_tenant_user = create(:user, name: '他テナントの受講生')
      create(:article, user: other_tenant_user, title: '他テナントの記事')
      get users_dash_boards_path(user_id: other_tenant_user.id)
      expect(response).to redirect_to(admins_users_path)
      expect(flash[:alert]).to eq 'アクセスできません'
    end
  end
end
