class ArticlesController < ApplicationController
  before_action :set_article, only: %i[ show edit update destroy toggle_status summary save_to_raindrop ]

  # GET /articles or /articles.json
  def index
    @reading = ArticleReading.new(Current.user, reading_options, list: "articles")

    respond_to do |format|
      format.html do
        @article_page = @reading.page
        @has_feeds = Current.user.feeds.exists?
      end
      format.json { @articles = ArticlePage.ordered(@reading.scope) }
    end
  end

  # GET /articles/1 or /articles/1.json
  def show
    return unless request.format.html?

    @reading = reading_context || ArticleReading.new(Current.user, { view: "all" }, list: "articles")
    @previous_article = @reading.neighbor(@article, direction: :newer)
    @next_article = @reading.neighbor(@article, direction: :older)
  end

  # GET /articles/new
  def new
    @article = Current.user.articles.build
  end

  # GET /articles/1/edit
  def edit
  end

  # POST /articles or /articles.json
  def create
    @article = Current.user.articles.build(article_params)

    respond_to do |format|
      if @article.save
        format.html { redirect_to @article, notice: "Article was successfully created." }
        format.json { render :show, status: :created, location: @article }
      else
        format.html { render :new, status: :unprocessable_entity }
        format.json { render json: @article.errors, status: :unprocessable_entity }
      end
    end
  end

  def toggle_status
    @reading = reading_context
    status = params[:status]
    raise ActionController::BadRequest, "Invalid article status" if status && !Article::STATUSES.value?(status)

    @article.with_lock do
      if status
        @article.update!(status: status)
      else
        @article.toggle_status!
      end
    end

    respond_to do |format|
      format.turbo_stream do
        if params[:source] == "list_view"
          render "toggle_list_status"
        else
          render "toggle_status"
        end
      end
      format.html do
        detail = article_path(@article, **(@reading&.detail_options || {}))
        if params[:source] == "list_view"
          redirect_back fallback_location: detail, allow_other_host: false, status: :see_other
        else
          redirect_to detail, notice: "Article status updated.", status: :see_other
        end
      end
      format.json { render json: { status: @article.status }, status: :ok }
    end
  end

  def check_read_status
    ids = params[:ids]
    read_ids = owned_articles.read.where(id: ids).pluck(:id)
    render json: { read_ids: read_ids }
  end

  def summary
    detail = article_path(@article, **(reading_context&.detail_options || {}))
    begin
      SummarizeArticle.new(@article).call

      respond_to do |format|
        format.turbo_stream
        format.html { redirect_to detail }
      end
    rescue => e
      flash[:alert] = e.message
      redirect_to detail
    end
  end

  # PATCH/PUT /articles/1 or /articles/1.json
  def update
    respond_to do |format|
      if @article.update(article_params)
        format.html { redirect_to @article, notice: "Article was successfully updated." }
        format.json { render :show, status: :ok, location: @article }
      else
        format.html { render :edit, status: :unprocessable_entity }
        format.json { render json: @article.errors, status: :unprocessable_entity }
      end
    end
  end

  # DELETE /articles/1 or /articles/1.json
  def destroy
    @article.destroy!

    respond_to do |format|
      format.html { redirect_to articles_path, status: :see_other, notice: "Article was successfully destroyed." }
      format.json { head :no_content }
    end
  end

  def save_to_raindrop
    @reading = reading_context
    SaveArticleToRaindrop.new(article: @article, user: Current.user).call

    respond_to do |format|
      format.turbo_stream do
        flash.now[:notice] = "Saved to Raindrop"
        render "save_to_raindrop"
      end
      format.html { redirect_to root_path, notice: "Saved to Raindrop" }
    end
  rescue ActiveRecord::RecordInvalid, StandardError => e
    Rails.logger.error("Save to Raindrop failed: #{e.message}")

    respond_to do |format|
      format.turbo_stream do
        flash.now[:alert] = "Failed to save article to Raindrop"
        render turbo_stream: [
          turbo_stream.replace(
            "save_to_raindrop_#{helpers.dom_id(@article)}",
            partial: "articles/raindrop_button",
            locals: { article: @article, reading: @reading }
          ),
          turbo_stream.update(
            helpers.dom_id(@article, :status_text),
            html: @article.status.capitalize
          ),
          turbo_stream.replace(
            helpers.dom_id(@article, :toggle_button),
            partial: "articles/toggle_button",
            locals: { article: @article, reading: @reading }
          )
        ]
      end
      format.html do
        redirect_to article_path(@article, **(@reading&.detail_options || {})), alert: "Failed to save article to Raindrop"
      end
    end
  end

  private

  def owned_articles
    Article.owned_by(Current.user)
  end

  def reading_options
    params.permit(:view, :q, :density, :before)
  end

  def reading_context
    return unless ArticleReading::LISTS.include?(params[:list])

    ArticleReading.new(Current.user, reading_options, list: params[:list])
  end

  def set_article
    @article = owned_articles.find(params.expect(:id))
  rescue ActiveRecord::RecordNotFound
    redirect_to articles_path, alert: "Article not found."
  end

  def article_params
    params.expect(article: [ :feed_id, :title, :url, :published_at, :status ]).tap do |attributes|
      if attributes.key?(:feed_id)
        attributes[:feed] = Current.user.feeds.find_by(id: attributes.delete(:feed_id))
      end
    end
  end
end
