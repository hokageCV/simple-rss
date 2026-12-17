class HomeController < ApplicationController
  before_action :set_user

  def index
    articles = @user.articles
      .includes(:feed)
      .where(feeds: { is_paused: false })
      .unread.last_two_weeks

    @article_page = ArticlePage.new(articles, before: params[:before])
    render "articles/page" if turbo_frame_request? && @article_page.after_id
  end

  def update_feeds
    result = FeedManager.fetch_and_save_feeds(@user.feeds.active.select(&:should_fetch?))
    alert = "Failed to update some feeds. Please try again." if result[:failed].any?
    redirect_to home_index_path, alert: alert
  rescue => e
    Rails.logger.error "🚨 Error updating feeds: #{e.message}"
    redirect_to home_index_path, alert: "Failed to update some feeds. Please try again."
  end

  private

  def set_user
    @user = Current.user
  end
end
