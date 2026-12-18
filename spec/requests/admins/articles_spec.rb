require 'rails_helper'

RSpec.describe "Admins::Articles", type: :request do
  describe "GET /index" do
    it "returns http success" do
      get "/admins/articles/index"
      expect(response).to have_http_status(:success)
    end
  end

  describe '記事一覧のページ送り' do
    let(:admin) { create(:admin, confirmed_at: '2020-01-01') }

    before(:each) do
      create_list(:article, 31, admin: admin, article_type: 'normal')
      sign_in admin
    end

    it '30 件ずつ並び、ページ送りから 2 ページ目の残りを開ける' do
      get admins_articles_url
      expect(response.body.scan(/>タイトル_\d+</).size).to eq 30
      expect(response.body).to include 'rel="next" href="/admins/articles?order=DESC&amp;page=2"'

      get admins_articles_url(page: 2)
      expect(response.body.scan(/>タイトル_\d+</).size).to eq 1
    end
  end
end
