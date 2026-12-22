require 'rails_helper'

RSpec.describe 'エラー画面の代わりに戻す URL' do
  let(:user) { create(:user, :a, confirmed_at: '2020-01-01') }
  let(:other_user) { create(:user, tenant: user.tenant, confirmed_at: '2020-01-01') }
  let(:admin) { create(:admin).tap(&:confirm) }

  describe '受講生' do
    before(:each) { sign_in user }

    context '他人の動画' do
      let!(:other_post) { create(:post, user: other_user, title: '他人の動画') }

      it '編集 URL を開くと動画一覧に戻り「アクセスできません」が出る' do
        get edit_users_post_path(other_post)
        expect(response).to redirect_to(users_posts_path)
        expect(flash[:alert]).to eq 'アクセスできません'
      end

      it '更新を送っても動画一覧に戻り、DB は変わらない' do
        patch users_post_path(other_post), params: { post: { title: '書き換え' } }
        expect(response).to redirect_to(users_posts_path)
        expect(other_post.reload.title).to eq '他人の動画'
      end
    end

    context 'つぶやき' do
      let!(:own_tweet) { create(:tweet, user: user) }

      it '作成の URL を直接開くとつぶやき一覧に戻る' do
        get new_users_tweet_path
        expect(response).to redirect_to(users_tweets_path)
      end

      it '作成のボタン（JS の要求）では今までどおりモーダルを返す' do
        get new_users_tweet_path, xhr: true, as: :js
        expect(response).to have_http_status(:ok)
      end

      it '自分のつぶやきの編集 URL を直接開くとつぶやき一覧に戻る' do
        get edit_users_tweet_path(own_tweet)
        expect(response).to redirect_to(users_tweets_path)
      end

      it '編集のボタン（JS の要求）では今までどおりモーダルを返す' do
        get edit_users_tweet_path(own_tweet), xhr: true, as: :js
        expect(response).to have_http_status(:ok)
      end
    end

    context '料金プランが無いとき' do
      it '一括払いの画面を開くとダッシュボードに戻り、理由が出る' do
        get new_users_checkout_path
        expect(response).to redirect_to(users_dash_boards_path)
        expect(flash[:alert]).to eq '料金プランがまだ設定されていません'
      end

      it '定額決済の画面を開くとダッシュボードに戻り、理由が出る' do
        get new_users_subscription_path
        expect(response).to redirect_to(users_dash_boards_path)
        expect(flash[:alert]).to eq '料金プランがまだ設定されていません'
      end
    end

    context '料金プランがあるとき' do
      it '一括払いの画面がそのまま開く' do
        ChargePlan.create!(admin: admin, charge_type: '一括払い', price: 1000, quantity: 10, amount: 10_000)
        get new_users_checkout_path
        expect(response).to have_http_status(:ok)
        expect(response.body).to include('10000円')
      end
    end

    it '受講生一覧の URL はダッシュボードに戻る' do
      get '/users/users'
      expect(response).to have_http_status(:found)
      expect(response).to redirect_to('/users/dash_boards')
    end

    it '使わなくなったアカウント編集の URL はダッシュボードに戻る' do
      get '/users/edit'
      expect(response).to have_http_status(:found)
      expect(response).to redirect_to('/users/dash_boards')
    end
  end

  describe 'ログイン前' do
    it 'Google ログインの入口を直接開くとログイン画面に戻る' do
      get '/users/auth/google_oauth2'
      expect(response).to have_http_status(:found)
      expect(response).to redirect_to('/users/sign_in')
    end

    it 'Google ログインのボタン（POST）の行き先は今までどおり Devise の入口のまま' do
      route = Rails.application.routes.recognize_path('/users/auth/google_oauth2', method: :post)
      expect(route).to include(controller: 'users/omniauth_callbacks', action: 'passthru')
    end
  end

  describe '管理者' do
    before(:each) { sign_in admin }

    it '料金設定の一覧の URL は料金設定の入力画面に戻る' do
      get '/admins/charge_plans'
      expect(response).to have_http_status(:found)
      expect(response).to redirect_to('/admins/charge_plans/new')
    end

    it '料金設定の登録（POST）は今までどおり create に届く' do
      route = Rails.application.routes.recognize_path('/admins/charge_plans', method: :post)
      expect(route).to include(controller: 'admins/charge_plans', action: 'create')
    end

    it '使わなくなった受講生の編集 URL は受講生の詳細に戻る' do
      get '/admins/users/3/edit'
      expect(response).to have_http_status(:found)
      expect(response).to redirect_to('/admins/users/3')
    end
  end

  describe 'マネージャー' do
    before(:each) { sign_in create(:manager) }

    it 'プロフィール一覧の URL はプロフィール詳細に戻る' do
      get '/managers/profiles'
      expect(response).to have_http_status(:found)
      expect(response).to redirect_to('/managers/profiles/managers_show')
    end
  end
end
