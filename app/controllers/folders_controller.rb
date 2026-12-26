class FoldersController < ApplicationController
  before_action :set_user
  before_action :set_folder, only: %i[ show edit update destroy refresh_feed mark_all_as_read ]

  def index
    @folders = @user.folders.order(:name)
  end

  def new
    @folder = @user.folders.build
  end

  def create
    @folder = @user.folders.build(safe_params)

    if @folder.save
      redirect_to folders_path, notice: "Folder created successfully."
    else
      render :new, status: :unprocessable_entity
    end
  end

  def show
    articles = @folder.articles.owned_by(@user).from_active_feeds.unread.last_two_weeks.includes(:feed)
    @article_page = ArticlePage.new(articles, before: params[:before])
    render "articles/page" if turbo_frame_request? && @article_page.after_id
  end

  def edit
  end

  def update
    ActiveRecord::Base.transaction do
      unless @folder.update(name: safe_params[:name], user_id: @user.id)
        raise ActiveRecord::Rollback
      end

      @folder.feed_folders.destroy_all
      feed_ids = Array(safe_params[:feed_ids]).reject(&:blank?)
      feed_ids.each do |feed_id|
        @folder.feed_folders.create!(feed_id: feed_id, user_id: @user.id)
      end
    end

    redirect_to @folder, notice: "Folder was successfully updated."
  rescue ActiveRecord::RecordInvalid
    render :edit, status: :unprocessable_entity
  end

  def refresh_feed
    feeds = @folder.feeds.active.where(user_id: @user.id)
    result = FeedManager.fetch_and_save_feeds(feeds.select(&:should_fetch?))
    alert = "Failed to update some feeds. Please try again." if result[:failed].any?
    redirect_to @folder, alert: alert
  end

  def destroy
    @folder.destroy!
    redirect_to folders_path, status: :see_other, notice: "Folder was successfully destroyed."
  end

  def mark_all_as_read
    @articles = @folder.articles.owned_by(@user).from_active_feeds.unread.last_two_weeks
    @articles.update_all(status: Article::STATUSES[:read])

    redirect_to @folder
  end

  private

  def safe_params
    params.require(:folder).permit(:name, feed_ids: [])
  end

  def set_user
    @user = Current.user
  end

  def set_folder
    @folder = @user.folders.find(params.expect(:id))
  end
end
