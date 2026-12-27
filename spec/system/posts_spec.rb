require 'rails_helper'

RSpec.describe 'Posts', type: :system do
  let!(:user) { create(:user) }

  before(:each) do
    user.confirm
    sign_in(user)
  end

  describe '動画投稿新規登録' do
    context '入力内容が正しい場合' do
      it '投稿に成功する' do
        visit new_users_post_path
        fill_in 'post_title', with: 'Rspec'
        fill_in 'post_text', with: 'Rspecに関する動画です。'
        fill_in 'post_youtube_url', with: 'https://www.youtube.com/watch?v=AgeJhUvEezo'
        click_button '登録する'
        expect(page).to have_content '動画を投稿しました'
        expect(page).to have_current_path users_post_path(Post.last), ignore_query: true
        expect(page).to have_content 'Rspec'
        expect(page).to have_content 'Rspecに関する動画です。'
      end
    end

    context '入力内容が正しくない場合' do
      it '投稿に失敗する' do
        visit new_users_post_path
        fill_in 'post_title', with: ''
        fill_in 'post_text', with: ''
        fill_in 'post_youtube_url', with: ''
        click_button '登録する'
        expect(page).to have_content 'タイトルを入力してください'
        expect(page).to have_current_path users_posts_path, ignore_query: true
      end
    end
  end

  describe '動画投稿編集' do
    let!(:post) { create(:post, title: 'Ruby', body: 'Ruby初心者向け', youtube_url: 'https://www.youtube.com/watch?v=AgeJhUvEezo', user: user) }

    context '編集内容が正しい場合' do
      it '更新に成功する' do
        visit users_posts_path
        click_button '︙'
        within('.card', text: 'Ruby') { click_link '編集' }
        fill_in 'post_title', with: 'Rails'
        fill_in 'post_text', with: 'Rails初心者向け'
        fill_in 'post_youtube_url', with: 'https://www.youtube.com/watch?v=AgeJhUvEezo'
        click_button '更新する'
        expect(page).to have_content '動画情報を更新しました'
        expect(page).to have_current_path users_post_path(post), ignore_query: true
        expect(page).to have_content 'Rails'
        expect(page).to have_content 'Rails初心者向け'
      end
    end

    context '編集内容が正しくない場合' do
      it '更新に失敗する' do
        visit users_posts_path
        click_button '︙'
        within('.card', text: 'Ruby') { click_link '編集' }
        fill_in 'post_title', with: 'Rails'
        fill_in 'post_text', with: ''
        fill_in 'post_youtube_url', with: 'https://www.youtube.com/watch?v=AgeJhUvEezo'
        click_button '更新する'
        expect(page).to have_content '内容を入力してください'
        expect(page).to have_current_path users_post_path(post), ignore_query: true
        expect(page).to have_field('post_title', with: 'Rails')
        expect(page).to have_field('post_text', placeholder: '内容 (必須 240文字まで)')
        expect(page).to have_field('post_youtube_url', with: 'https://www.youtube.com/watch?v=AgeJhUvEezo')
      end
    end

    context '自分以外の投稿の場合' do
      let!(:user_a) { create(:user, name: 'タモリ') }
      let!(:other_post) { create(:post, title: 'SQL', body: 'SQL説明動画パート１', youtube_url: 'https://www.youtube.com/watch?v=AgeJhUvEezo', user: user_a) }

      it '編集できないこと' do
        visit users_posts_path
        within('.card', text: 'SQL') do
          click_button '︙'
          expect(page).to have_link '閲覧'
          expect(page).not_to have_link '編集'
          expect(page).not_to have_link '削除'
        end
      end
    end
  end

  describe '動画投稿一覧' do
    let(:user_1) { create(:user, name: '鈴木一郎') }
    let(:user_2) { create(:user, name: '大谷翔平') }
    let!(:my_post) { create(:post, title: 'Ruby', body: 'Rubyについての動画です', youtube_url: 'https://www.youtube.com/watch?v=AgeJhUvEezo', created_at: DateTime.new(2023, 11, 10), user: user_1) }
    let!(:post_1) { create(:post, title: 'SQL', body: 'SQLについての動画です', youtube_url: 'https://www.youtube.com/watch?v=AgeJhUvEezo', created_at: DateTime.new(2023, 11, 11), user: user_2) }
    let!(:post_2) { create(:post, title: 'JS', body: 'Javascriptについての動画です', youtube_url: 'https://www.youtube.com/watch?v=AgeJhUvEezo', created_at: DateTime.new(2023, 11, 12), user: user_1) }

    it '全ての動画投稿が表示されること' do
      visit users_posts_path
      expect(page).to have_content 'Ruby'
      expect(page).to have_content 'SQLについての動画です'
      expect(page).to have_selector('iframe[src*="youtube.com/embed"]')
    end

    context '並べ替えをする場合' do
      it '投稿日の古い順に並び替えができること' do
        visit users_posts_path
        click_button '並べ替え'
        select '古い順', from: 'sort-select'
        click_button '並べ替える'
        expect(page).to have_current_path(/order=ASC/)
        expect(page).to have_css('.card-title', count: 3)
        expect(all('.card-title').map(&:text)).to eq %w[Ruby SQL JS]
      end

      it '投稿日の新しい順に並び替えができること' do
        visit users_posts_path
        click_button '並べ替え'
        select '新しい順', from: 'sort-select'
        click_button '並べ替える'
        expect(page).to have_current_path(/order=DESC/)
        expect(page).to have_css('.card-title', count: 3)
        expect(all('.card-title').map(&:text)).to eq %w[JS SQL Ruby]
      end
    end

    context '絞り込み検索をする場合' do
      it '投稿者名で絞り込みができること' do
        visit users_posts_path
        click_button '絞り込み検索'
        fill_in 'input-author', with: '鈴木一郎'
        click_button '検索する'
        expect(page).to have_css('.card-title', count: 2)
        expect(page).to have_css('.card-title', text: 'Ruby')
        expect(page).to have_css('.card-title', text: 'JS')
      end

      it 'タイトルで絞り込みができること' do
        visit users_posts_path
        click_button '絞り込み検索'
        fill_in 'input-title', with: 'SQL'
        click_button '検索する'
        expect(page).to have_css('.card-title', count: 1)
        expect(page).to have_css('.card-title', text: 'SQL')
      end

      it '投稿日で絞り込みができること' do
        visit users_posts_path
        click_button '絞り込み検索'
        fill_in 'input-start', with: Date.new(2023, 11, 10)
        fill_in 'input-finish', with: Date.new(2023, 11, 11)
        click_button '検索する'
        expect(page).to have_css('.card-title', count: 2)
        expect(page).to have_css('.card-title', text: 'Ruby')
        expect(page).to have_css('.card-title', text: 'SQL')
      end
    end
  end

  describe '動画投稿削除' do
    let(:admin) { create(:admin) }
    let!(:my_post) { create(:post, title: 'Ruby', body: 'Rubyについての動画です', youtube_url: 'https://www.youtube.com/watch?v=AgeJhUvEezo', created_at: DateTime.new(2023, 11, 10), user: user) }
    let!(:admin_post) { create(:post, title: 'SQL', body: 'SQLについての動画です', youtube_url: 'https://www.youtube.com/watch?v=AgeJhUvEezo', created_at: DateTime.new(2023, 11, 11), admin: admin) }

    it '自分の投稿を削除できること' do
      visit users_posts_path
      within('.card', text: 'Ruby') do
        click_button '︙'
        accept_confirm { click_link '削除' }
      end
      expect(page).to have_no_css('.card-title', text: 'Ruby')
      expect(Post.exists?(my_post.id)).to be false
    end

    it '他人の投稿を削除できないこと' do
      visit users_posts_path
      within('.card', text: 'SQL') do
        click_button '︙'
        expect(page).not_to have_link '削除'
      end
    end
  end
end
