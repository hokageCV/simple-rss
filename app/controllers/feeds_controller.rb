class FeedsController < ApplicationController
  before_action :set_feed, only: %i[ show edit update destroy update_articles toggle_pause ]

  # GET /feeds or /feeds.json
  def index
    filters = params.permit(:q, :sort)
    @query = filters[:q].to_s.strip.first(200)
    @sort = filters[:sort].presence_in(%w[name unread refreshed]) || "name"
    subscriptions = Current.user.feeds
    @feeds = subscriptions.alphabetically.order(:id)
    if @query.present?
      pattern = "%#{Feed.sanitize_sql_like(@query)}%"
      columns = Feed.arel_table
      @feeds = @feeds.where(columns[:name].matches(pattern).or(columns[:url].matches(pattern)))
    end
    @feeds = @feeds.to_a
    @subscription_count = @query.present? ? subscriptions.count : @feeds.size
    @unread_counts = Article.owned_by(Current.user).unread.where(feed_id: @feeds.map(&:id)).group(:feed_id).count
    @feeds = case @sort
    when "unread"
      @feeds.sort_by { |feed| [ -@unread_counts.fetch(feed.id, 0), feed.name.to_s.downcase, feed.id ] }
    when "refreshed"
      @feeds.sort_by { |feed| [ -feed.last_refreshed_at.to_f, feed.name.to_s.downcase, feed.id ] }
    else
      @feeds
    end
    @paused_feeds, @active_feeds = @feeds.partition(&:is_paused?)
  end

  def share
    @feeds = Current.user.feeds.alphabetically
  end

  # GET /feeds/1 or /feeds/1.json
  def show
    @articles = @feed.articles.owned_by(Current.user).unread.recent_first
    @unread_count = @articles.load.size
  end

  # GET /feeds/new
  def new
    @feed = Feed.new
  end

  # GET /feeds/1/edit
  def edit
  end

  # POST /feeds or /feeds.json
  def create
    @feed = Current.user.feeds.build(feed_params.except(:generator))
    saved = @feed.valid? && subscribe

    respond_to do |format|
      if saved
        format.html { redirect_to @feed, notice: "Feed was successfully created." }
        format.json { render :show, status: :created, location: @feed }
      else
        format.html { render :new, status: :unprocessable_entity }
        format.json { render json: @feed.errors, status: :unprocessable_entity }
      end
    end
  end

  # PATCH/PUT /feeds/1 or /feeds/1.json
  def update
    saved = @feed.with_lock do
      @feed.assign_attributes(feed_params)
      if @feed.will_save_change_to_url?
        @feed.assign_attributes(etag: nil, last_modified: nil, content_hash: nil, last_refreshed_at: nil)
      end
      @feed.save
    end

    respond_to do |format|
      if saved
        format.html { redirect_to @feed, notice: "Feed was successfully updated." }
        format.json { render :show, status: :ok, location: @feed }
      else
        format.html { render :edit, status: :unprocessable_entity }
        format.json { render json: @feed.errors, status: :unprocessable_entity }
      end
    end
  end

  def update_articles
    include_all_articles = params[:include_all_articles].present?
    result = RefreshFeedService.new(@feed, include_all_articles:).call
    if result == :updated || (include_all_articles && result != :failed)
      @articles = @feed.articles.owned_by(Current.user).recent_first
    end
    @refresh_message = {
      updated: "Feed refreshed.",
      unchanged: "No new articles.",
      failed: "Could not refresh this feed. Please try again."
    }.fetch(result)
    @unread_count = @feed.articles.owned_by(Current.user).unread.count

    respond_to do |format|
      format.turbo_stream
      format.html do
        flash_key = result == :failed ? :alert : :notice
        redirect_to @feed, status: :see_other, flash: { flash_key => @refresh_message }
      end
    end
  end

  def toggle_pause
    if @feed.update(is_paused: !@feed.is_paused)
      flash[:notice] = "Feed was successfully #{@feed.is_paused ? 'paused' : 'resumed'}."
    else
      flash[:alert] = "Failed to update feed status."
    end

    redirect_to @feed, status: :see_other
  end

  # DELETE /feeds/1 or /feeds/1.json
  def destroy
    @feed.destroy!

    respond_to do |format|
      format.html { redirect_to feeds_path, status: :see_other, notice: "Feed was successfully destroyed." }
      format.json { head :no_content }
    end
  end

  private

  # Use callbacks to share common setup or constraints between actions.
  def set_feed
    @feed = Current.user.feeds.find(params.expect(:id))
  end

  def feed_params
    params.expect(feed: [ :url, :generator, :skip_summarization, :fetch_interval ]).tap do |permitted_params|
      permitted_params[:url]&.strip!
    end
  end

  def subscribe
    result = FetchFeedService.new(@feed.url).call
    data = result[:feed_data]
    @feed.name = data&.dig(:name).presence || "No name"
    @feed.generator = feed_generator(@feed.url)
    @feed.skip_summarization = true if [ Feed::GENERATORS[:youtube], Feed::GENERATORS[:reddit] ].include?(@feed.generator)
    if result[:status] == 200
      @feed.assign_attributes(
        etag: result[:etag], last_modified: result[:last_modified],
        content_hash: result[:content_hash], last_refreshed_at: Time.current
      )
    end

    return false unless @feed.save

    SaveArticlesService.new(@feed, data[:articles]).call if data&.dig(:articles).present?
    true
  end

  def feed_generator(url)
    url = url.downcase

    if [ "youtube" ].any? { |substr| url.include?(substr) }
      Feed::GENERATORS[:youtube]
    elsif [ "reddit" ].any? { |substr| url.include?(substr) }
      Feed::GENERATORS[:reddit]
    elsif [ "substack" ].any? { |substr| url.include?(substr) }
      Feed::GENERATORS[:substack]
    else
      Feed::GENERATORS[:default]
    end
  end
end
