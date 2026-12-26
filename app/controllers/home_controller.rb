class HomeController < ApplicationController
  before_action :set_user

  def index
    @reading = ArticleReading.new(@user, params.permit(:view, :q, :density, :before), list: "home")
    @article_page = @reading.page
    @has_feeds = @user.feeds.exists? unless turbo_frame_request?
    render "articles/page" if turbo_frame_request? && @reading.auto_paginate? && @article_page.after_id
  end

  def update_feeds
    reading = ArticleReading.new(@user, params.permit(:view, :q, :density), list: "home")
    return_path = home_index_path(**reading.filters)
    result = FeedManager.fetch_and_save_feeds(@user.feeds.active.select(&:should_fetch?))
    alert = "Failed to update some feeds. Please try again." if result[:failed].any?
    redirect_to return_path, alert: alert
  rescue => e
    Rails.logger.error "🚨 Error updating feeds: #{e.message}"
    redirect_to return_path || home_index_path, alert: "Failed to update some feeds. Please try again."
  end

  private

  def set_user
    @user = Current.user
  end
end
