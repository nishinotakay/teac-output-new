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
end
