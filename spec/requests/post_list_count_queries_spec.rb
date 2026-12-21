require 'rails_helper'

RSpec.describe '動画一覧のいいね・コメントの件数' do
  let(:admin) { create(:admin).tap(&:confirm) }
  let(:user) { create(:user, :a, confirmed_at: '2020-01-01', tenant: admin.tenant) }
  let(:per_post_query) { /SELECT COUNT\(\*\) FROM `(likes|post_comments)`|FROM `(likes|post_comments)` WHERE `\2`\.`post_id` = / }

  before(:each) do
    create_list(:post, 3, user: user, admin: nil).each do |post|
      Like.create!(user: user, post: post)
      PostComment.create!(user: user, post: post, content: 'コメント')
    end
  end

  def per_post_like_and_comment_queries
    per_post_queries = []
    subscriber = ActiveSupport::Notifications.subscribe('sql.active_record') do |*, payload|
      per_post_queries << payload[:sql] if payload[:sql].match?(per_post_query)
    end
    yield
    per_post_queries
  ensure
    ActiveSupport::Notifications.unsubscribe(subscriber)
  end

  it '管理者の動画一覧では、動画ごとにいいね・コメントの件数や行を読む SQL を流さない' do
    sign_in admin
    queries = per_post_like_and_comment_queries { get admins_posts_path }
    expect(response).to have_http_status(:ok)
    expect(queries).to be_empty
  end

  it '受講生の動画一覧では、動画ごとにいいね・コメントの件数や行を読む SQL を流さない' do
    sign_in user
    queries = per_post_like_and_comment_queries { get users_posts_path }
    expect(response).to have_http_status(:ok)
    expect(queries).to be_empty
  end
end
