class ArticlePage
  PER_PAGE = 50

  attr_reader :articles, :after_id, :next_cursor

  def initialize(scope, before: nil)
    scope = before_cursor(scope, before) if before.present?
    @articles = scope.order(published_at: :desc, id: :desc).limit(PER_PAGE + 1).to_a
    return unless @articles.size > PER_PAGE

    @articles.pop
    last_article = @articles.last
    @next_cursor = "#{last_article.published_at.iso8601(6)},#{last_article.id}"
  end

  private

  def before_cursor(scope, cursor)
    timestamp, _, id = cursor.to_s.rpartition(",")
    published_at = Time.iso8601(timestamp)
    @after_id = Integer(id, 10)
    articles = Article.arel_table

    older = articles[:published_at].lt(published_at)
    same_time_with_lower_id = articles[:published_at].eq(published_at).and(articles[:id].lt(@after_id))
    scope.where(older.or(same_time_with_lower_id))
  rescue ArgumentError
    raise ActionController::BadRequest, "Invalid article cursor"
  end
end
