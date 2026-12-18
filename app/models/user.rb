# frozen_string_literal: true

class User < ApplicationRecord
  # Include default devise modules. Others available are:
  # :lockable, :timeoutable, :trackable and :omniauthable
  devise :database_authenticatable, :registerable,
    :recoverable, :rememberable, :validatable,
    :confirmable,
    :omniauthable, omniauth_providers: %i[google_oauth2 line facebook]
  after_create :create_default_folder

  belongs_to :tenant
  belongs_to :proaka, class_name: 'Proaka', foreign_key: 'プロアカ_id'

  # リクエスト中に current_tenant が判明していれば、そのテナントの行だけを見せる。
  # 未設定（コンソール/マイグレーション/managerとしての操作等）の場合は絞り込まない。
  scope :in_current_tenant, -> { Current.tenant ? where(tenant: Current.tenant) : all }
  default_scope { in_current_tenant }
  scope :not_cancelled, -> { where(cancelled_at: nil) }

  has_many :articles, dependent: :destroy
  has_many :posts, dependent: :destroy
  has_one :profile, dependent: :destroy
  has_many :tweets, dependent: :destroy
  has_many :inquiries, dependent: :destroy
  has_many :tweet_comments, dependent: :destroy
  has_many :article_comments, dependent: :destroy
  has_many :likes, dependent: :destroy
  has_many :chat_room_users
  has_many :chat_rooms, through: :chat_room_users
  has_many :chat_messages
  has_many :post_comments, dependent: :destroy
  has_many :stocks, dependent: :destroy
  has_many :folders, dependent: :destroy
  has_many :active_relationships, class_name: "Relationship", foreign_key: "follower_id", dependent: :destroy
  has_many :passive_relationships, class_name: "Relationship", foreign_key: "followed_id", dependent: :destroy
  has_many :followings, through: :active_relationships, source: :followed
  has_many :followers, through: :passive_relationships, source: :follower
  has_many :learning_status, class_name: "Learning", foreign_key: "learner_id", dependent: :destroy #学習している関連付け

  VALID_EMAIL_REGEX = /\A[\w+\-.]+@[a-z\d\-.]+\.[a-z]+\z/i
  validates :email, presence: true, uniqueness: true, format: { with: VALID_EMAIL_REGEX }
  validates :name,  presence: true, length: { in: 1..10 }
  validates :age,   allow_nil: true, numericality: { greater_than_or_equal_to: 10 }
  validates :profile, length: { maximum: 200 } # 追記
  validates :uid, uniqueness: { scope: :provider }, allow_nil: true

  enum :gender, { male: 0, female: 1, other: 2 }

  def self.sort_filter(order, filter)
    artcl_min = filter[:articles_min].blank? ? 0 : filter[:articles_min]
    artcl_max = filter[:articles_max].blank? ? Article.count : filter[:articles_max]
    posts_min = filter[:posts_min].blank? ? 0 : filter[:posts_min]
    posts_max = filter[:posts_max].blank? ? Post.count : filter[:posts_max]
    tweets_min = filter[:tweets_min].blank? ? 0 : filter[:tweets_min]
    tweets_max = filter[:tweets_max].blank? ? Tweet.count : filter[:tweets_max]
  
    users = where(["name like ? and email like ?", "%#{filter[:name]}%", "%#{filter[:email]}%"])
      .left_joins(:articles).left_joins(:posts).left_joins(:tweets).group("users.id")
      .having("count(distinct articles.id) between ? and ?", artcl_min, artcl_max)
      .having("count(distinct posts.id) between ? and ?", posts_min, posts_max)
      .having("count(distinct tweets.id) between ? and ?", tweets_min, tweets_max)
    direction = order[1].to_s.upcase == 'ASC' ? :asc : :desc
    counted_models = { articles: Article, posts: Post, tweets: Tweet }

    if counted_models.key?(order[0])
      posted_count = Arel::Nodes::Count.new([counted_models[order[0]].arel_table[:id]], true)
      users.order(posted_count.public_send(direction))
    else
      users.order(order[0] => direction)
    end
  end  

  def social_profile(provider)
    social_profiles.select { |sp| sp.provider == provider.to_s }.first
  end

  def set_values(omniauth)
    return if provider.to_s != omniauth["provider"].to_s || uid != omniauth["uid"]
    credentials = omniauth["credentials"]
    info = omniauth["info"]

    access_token = credentials["refresh_token"]
    access_secret = credentials["secret"]
    credentials = credentials.to_json
    name = info["name"]
    # self.set_values_by_raw_info(omniauth['extra']['raw_info'])
  end

  def set_values_by_raw_info(raw_info)
    self.raw_info = raw_info.to_json
    self.save!
  end

  def article_already_liked?(article_id)
    likes.where(article_id: article_id).exists?
  end

  def self.from_omniauth(auth)
    where(provider: auth.provider, uid: auth.uid).first_or_create do |user|
      user.name = auth.info.name
      user.email = auth.info.email
      user.password = Devise.friendly_token[0,20]
      user.confirmed_at = Time.now
    end
  end

  def post_already_liked?(post_id)
    likes.where(post_id: post_id).exists?
  end

  def stock?(article)
    stocks.exists?(article_id: article.id)
  end

  def follow(user)
    active_relationships.create(followed_id: user.id)
  end

  def unfollow(user)
    active_relationships.find_by(followed_id: user.id).destroy
  end

  def following?(user)
    followings.include?(user)
  end

  def completed?(article)
    learning_status.exists?(learned_article_id: article.id, completed: true)
  end 

  def cancelled?
    cancelled_at.present?
  end

  # 二重に解約しても最初の解約日時を残す
  def cancel!
    return if cancelled?

    update!(cancelled_at: Time.current)
  end

  def resume!
    return unless cancelled?

    update!(cancelled_at: nil)
  end

  # 旧 ERB 画面（Devise）のログインも止める
  def active_for_authentication?
    super && !cancelled?
  end

  def inactive_message
    cancelled? ? :cancelled : super
  end

  # 「未分類」が自動作成される前に登録した受講生にも用意する
  def default_folder
    folders.find_or_create_by!(name: Folder::DEFAULT_NAME)
  rescue ActiveRecord::RecordNotUnique, ActiveRecord::RecordInvalid
    # 同時に開いた別のリクエストが先に作った
    folders.find_by!(name: Folder::DEFAULT_NAME)
  end

  # 「未分類」にはフォルダ行が無い自分の記事も数える
  def folder_articles_counts
    counts = ArticleFolder.where(folder_id: folders.select(:id)).group(:folder_id).count
    articles_without_folder = articles.where.not(id: ArticleFolder.select(:article_id)).count
    default_folder_id = default_folder.id
    counts.merge(default_folder_id => counts.fetch(default_folder_id, 0) + articles_without_folder)
  end

  private

  def create_default_folder
    folders.create(name: Folder::DEFAULT_NAME)
  end
end
