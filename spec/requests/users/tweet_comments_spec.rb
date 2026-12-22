require 'rails_helper'

RSpec.describe 'Users::TweetComments' do
  let(:user) { create(:user) }
  let(:tweet) { create(:tweet) }
  let!(:first_comment) { create(:tweet_comment, user: user, tweet: tweet, content: '1件目') }
  let!(:second_comment) { create(:tweet_comment, user: user, tweet: tweet, content: '2件目') }

  before(:each) do
    user.confirm
    sign_in user
  end

  describe 'DELETE /users/tweets/:tweet_id/tweet_comments/:id' do
    it '押したコメントだけが消え、同じつぶやきの詳細に戻ること' do
      delete users_tweet_tweet_comment_path(tweet, second_comment)
      expect(response).to redirect_to(users_tweet_path(tweet))
      expect(TweetComment.exists?(second_comment.id)).to be(false)
      expect(TweetComment.exists?(first_comment.id)).to be(true)
    end

    it '他人のコメントは消えず、同じつぶやきの詳細に戻ること' do
      others_comment = create(:tweet_comment, tweet: tweet, content: '他人')
      delete users_tweet_tweet_comment_path(tweet, others_comment)
      expect(response).to redirect_to(users_tweet_path(tweet))
      expect(TweetComment.exists?(others_comment.id)).to be(true)
    end
  end

  describe 'PATCH /users/tweets/:tweet_id/tweet_comments/:id' do
    it '押したコメントが更新され、同じつぶやきの詳細に戻ること' do
      patch users_tweet_tweet_comment_path(tweet, second_comment), params: { tweet_comment: { content: '書き換え' } }
      expect(response).to redirect_to(users_tweet_path(tweet))
      expect(second_comment.reload.content).to eq('書き換え')
    end
  end

  describe 'POST /users/tweets/:tweet_id/tweet_comments' do
    # Rails 7.2 以降は設定済みの :inline のままになり、have_enqueued_mail が使えないため
    around(:each) do |example|
      original_adapter = ActiveJob::Base.queue_adapter
      ActiveJob::Base.queue_adapter = :test
      example.run
    ensure
      ActiveJob::Base.queue_adapter = original_adapter
    end

    def post_comment(target_tweet, content)
      comment_params = { content: content, tweet_id: target_tweet.id, recipient_id: target_tweet.user_id }
      post users_tweet_tweet_comments_path(target_tweet), params: { tweet_comment: comment_params }
    end

    it '他人のつぶやきへのコメントでは、つぶやきの持ち主にメールを送ること' do
      expect { post_comment(tweet, '他人へのコメント') }
        .to have_enqueued_mail(TweetMailer, :comment_notification).with(tweet.user, user, '他人へのコメント', users_tweet_url(tweet))
    end

    it '自分のつぶやきへの自分のコメントでは、メールを送らないこと' do
      own_tweet = create(:tweet, user: user)
      expect { post_comment(own_tweet, '自分へのコメント') }.not_to have_enqueued_mail(TweetMailer, :comment_notification)
      expect(own_tweet.tweet_comments.last.content).to eq '自分へのコメント'
    end
  end
end
