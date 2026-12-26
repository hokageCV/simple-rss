class FoldersController < ApplicationController
  before_action :set_user
  before_action :set_folder, only: %i[ show edit update destroy refresh_feed mark_all_as_read ]
  before_action :set_feed_choices, only: %i[ new create edit update ]

  def index
    @folders = @user.folders.order(:name).to_a
    memberships = @user.feed_folders.where(folder_id: @folders.map(&:id), feed_id: @user.feeds.select(:id))
    @feeds_by_folder = memberships.includes(:feed).group_by(&:folder_id).transform_values { |rows| rows.map(&:feed) }
    @unread_by_feed = recent_unread.where(feed_id: memberships.select(:feed_id)).group(:feed_id).count
  end

  def new
    @folder = @user.folders.build
  end

  def create
    @folder = @user.folders.build

    if save_folder
      redirect_to folders_path, notice: "Folder created successfully."
    else
      render :new, status: :unprocessable_entity
    end
  end

  def show
    articles = recent_unread.where(feed_id: folder_feeds.select(:id))
    @article_page = ArticlePage.new(articles.includes(:feed), before: params[:before])
    return render "articles/page" if turbo_frame_request? && @article_page.after_id

    @feeds = folder_feeds.to_a
    @unread_count = articles.count
  end

  def edit
    @selected_feed_ids = folder_feeds.ids
  end

  def update
    if save_folder
      redirect_to @folder, notice: "Folder was successfully updated."
    else
      render :edit, status: :unprocessable_entity
    end
  end

  def refresh_feed
    feeds = folder_feeds.active
    result = FeedManager.fetch_and_save_feeds(feeds.select(&:should_fetch?))
    alert = "Failed to update some feeds. Please try again." if result[:failed].any?
    redirect_to @folder, alert: alert
  end

  def destroy
    @folder.destroy!
    redirect_to folders_path, status: :see_other, notice: "Folder was successfully destroyed."
  end

  def mark_all_as_read
    recent_unread.where(feed_id: folder_feeds.select(:id)).update_all(status: Article::STATUSES[:read])

    redirect_to @folder
  end

  private

  def folder_feeds
    @user.feeds.where(id: @user.feed_folders.where(folder: @folder).select(:feed_id))
  end

  def recent_unread
    Article.owned_by(@user).from_active_feeds.unread.last_two_weeks
  end

  def set_feed_choices
    @feed_choices = @user.feeds.alphabetically
    @selected_feed_ids = []
  end

  def save_folder
    attributes = safe_params
    @folder.name = attributes[:name]
    submitted = Array(attributes[:feed_ids]).map(&:to_s).reject(&:blank?).uniq
    @selected_feed_ids = @feed_choices.filter_map { |feed| feed.id if submitted.include?(feed.id.to_s) }
    @folder.valid?
    if @selected_feed_ids.size != submitted.size
      @folder.errors.add(:base, "Choose only feeds from your subscriptions.")
    end
    return false if @folder.errors.any?

    Folder.transaction do
      # Serialize membership replacement, including edits that only change the checklist.
      Folder.where(id: @folder.id).lock.pick(:id) if @folder.persisted?
      @folder.save!
      memberships = @folder.feed_folders
      memberships.where.not(feed_id: @selected_feed_ids, user_id: @user.id).destroy_all
      (@selected_feed_ids - memberships.pluck(:feed_id)).each do |feed_id|
        memberships.create!(feed_id: feed_id, user: @user)
      end
    end
    true
  rescue ActiveRecord::RecordInvalid => error
    @folder.errors.add(:base, "Could not save the selected feeds.") unless error.record == @folder
    false
  end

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
