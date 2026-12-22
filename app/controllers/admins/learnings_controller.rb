module Admins
  class LearningsController < Admins::Base
    before_action :authenticate_admin!

    def index
      e_learning_articles = Article.where(article_type: 'e-learning').order(:id)
      @e_learning_articles = e_learning_articles.page(params[:page]).per(10)
      # ページの先頭の記事を開けるかは、前のページの最後の記事を読み終えたかで決まる
      @previous_article_id = e_learning_articles.where(id: ...@e_learning_articles.first.id).last&.id if @e_learning_articles.any?
      @completed_article_ids = current_admin.learning_status.where(completed: true).pluck(:learned_article_id).to_set
    end

    def show
      @learning_article = Article.find(params[:id])
    end

    def create
      article = Article.find(params[:article_id])
      learning = current_admin.learning_status.find_or_initialize_by(learned_article_id: article.id)
      if learning.completed
        redirect_to admins_learnings_path
      else
        learning.update(completed: true)
        redirect_to admins_learnings_path
      end
    end
  end
end
