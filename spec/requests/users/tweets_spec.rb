require 'rails_helper'

RSpec.describe "Users::Tweets", type: :request do
  describe "GET /index" do
    it "returns http success" do
      get "/users/tweets/index"
      expect(response).to have_http_status(:success)
    end
  end

  describe 'PATCH /users/tweets/:id' do
    let(:user) { create(:user) }
    let(:tweet) { create(:tweet, user: user) }

    before(:each) do
      user.confirm
      sign_in user
    end

    it '非同期の更新に成功したら、一覧へ移る JS を返してお知らせを残す' do
      patch users_tweet_path(tweet), params: { tweet: { post: '編集後のつぶやき' } }, xhr: true, headers: { 'Accept' => 'text/javascript' }
      expect(response.body).to eq "window.location.assign('#{users_tweets_url}');"
      expect(flash[:success]).to eq '編集成功しました。'
      expect(tweet.reload.post).to eq '編集後のつぶやき'
    end
  end
end
