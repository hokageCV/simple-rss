class ArticleReading
  LISTS = %w[home articles].freeze

  attr_reader :list, :query, :before

  def initialize(user, options, list:)
    @user = user
    @list = list
    @query = options[:q].to_s.strip.first(200)
    @all = options[:view] == "all"
    @compact = options[:density] == "compact"
    @before = options[:before].presence
  end

  def scope
    articles = Article.owned_by(@user)
    articles = articles.from_active_feeds if home?
    articles = articles.unread unless all?
    articles = articles.last_two_weeks if auto_paginate?
    return articles if query.blank?

    pattern = "%#{Article.sanitize_sql_like(query)}%"
    columns = Article.arel_table
    articles.where(columns[:title].matches(pattern).or(columns[:description].matches(pattern)))
  end

  def page
    ArticlePage.new(scope.includes(:feed), before: before)
  end

  def neighbor(article, direction:)
    ArticlePage.relative_to(scope, published_at: article.published_at, id: article.id, direction: direction).first
  end

  def home? = list == "home"
  def all? = @all
  def compact? = @compact
  def auto_paginate? = home? && !all? && query.blank?

  def filters
    { view: ("all" if all?), q: query.presence, density: ("compact" if compact?) }.compact
  end

  def detail_options
    filters.merge(list: list, before: before).compact
  end
end
