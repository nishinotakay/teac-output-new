require 'rails_helper'

RSpec.describe '動画一覧のいいね・コメントの件数' do
  let(:admin) { create(:admin).tap(&:confirm) }
  let(:user) { create(:user, :a, confirmed_at: '2020-01-01', tenant: admin.tenant) }

  before(:each) do
    create_list(:post, 3, user: user, admin: nil).each do |post|
      Like.create!(user: user, post: post)
      PostComment.create!(user: user, post: post, content: 'コメント')
    end
  end

  def count_queries_for_like_and_comment_counts
    count_queries = []
    subscriber = ActiveSupport::Notifications.subscribe('sql.active_record') do |*, payload|
      count_queries << payload[:sql] if payload[:sql].match?(/SELECT COUNT\(\*\) FROM `(likes|post_comments)`/)
    end
    yield
    count_queries
  ensure
    ActiveSupport::Notifications.unsubscribe(subscriber)
  end

  it '管理者の動画一覧では、動画ごとに件数の SQL を流さない' do
    sign_in admin
    queries = count_queries_for_like_and_comment_counts { get admins_posts_path }
    expect(response).to have_http_status(:ok)
    expect(queries).to be_empty
  end

  it '受講生の動画一覧では、動画ごとに件数の SQL を流さない' do
    sign_in user
    queries = count_queries_for_like_and_comment_counts { get users_posts_path }
    expect(response).to have_http_status(:ok)
    expect(queries).to be_empty
  end
end
