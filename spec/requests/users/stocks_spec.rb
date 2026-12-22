require 'rails_helper'

RSpec.describe 'Users::Stocks' do
  let(:user) { create(:user, :a, confirmed_at: '2020-01-01') }
  let(:other_user) { create(:user, tenant: user.tenant, confirmed_at: '2020-01-01') }
  let!(:liked_article) { create(:article, user: other_user) }
  let!(:unliked_article) { create(:article, user: other_user) }

  before(:each) do
    [liked_article, unliked_article].each { |article| Stock.create!(user: user, article: article) }
    Like.create!(user: user, article: liked_article)
    Like.create!(user: other_user, article: liked_article)
    Like.create!(user: other_user, article: unliked_article)
    ArticleComment.create!(user: other_user, article: liked_article, content: 'コメント')
    sign_in user
    get users_stocks_path
  end

  it '本人がいいねした記事は塗りつぶしのハートと件数、していない記事は枠だけのハートと件数が出る' do
    document = Nokogiri::HTML(response.body)
    expect(document.css('.fa-solid.fa-heart').map { |icon| icon.next.text.strip }).to eq ['2']
    expect(document.css('.fa-regular.fa-heart').map { |icon| icon.next.text.strip }).to eq ['1']
  end

  it 'コメントの件数が出る' do
    expect(Nokogiri::HTML(response.body).at_css('.fa-comment').text.strip).to eq '&nbsp1'
  end

  it '投稿者のセルは重複する id ではなく class で出る' do
    document = Nokogiri::HTML(response.body)
    expect(document.css('.article-author').size).to eq 2
    expect(document.css('#article-authur')).to be_empty
  end
end
