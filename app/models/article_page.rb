class ArticlePage
  PER_PAGE = 50

  attr_reader :articles, :after_id, :next_cursor

  def self.ordered(scope, direction: :older)
    columns = Article.arel_table
    if direction == :older
      scope.reorder(columns[:published_at].desc.nulls_last, columns[:id].desc)
    else
      scope.reorder(columns[:published_at].asc.nulls_first, columns[:id].asc)
    end
  end

  def self.relative_to(scope, published_at:, id:, direction: :older)
    columns = Article.arel_table
    date = columns[:published_at]
    if direction == :older
      same_date = date.eq(published_at).and(columns[:id].lt(id))
      relative = published_at ? date.lt(published_at).or(date.eq(nil)).or(same_date) : same_date
    else
      same_date = date.eq(published_at).and(columns[:id].gt(id))
      relative = published_at ? date.gt(published_at).or(same_date) : date.not_eq(nil).or(same_date)
    end

    ordered(scope.where(relative), direction: direction)
  end

  def initialize(scope, before: nil)
    scope = before.present? ? before_cursor(scope, before) : self.class.ordered(scope)
    @articles = scope.limit(PER_PAGE + 1).to_a
    return unless @articles.size > PER_PAGE

    @articles.pop
    last_article = @articles.last
    @next_cursor = "#{last_article.published_at&.iso8601(6)},#{last_article.id}"
  end

  private

  def before_cursor(scope, cursor)
    timestamp, delimiter, id = cursor.to_s.rpartition(",")
    raise ArgumentError if delimiter.empty?

    published_at = Time.iso8601(timestamp) if timestamp.present?
    @after_id = Integer(id, 10)
    self.class.relative_to(scope, published_at: published_at, id: @after_id)
  rescue ArgumentError
    raise ActionController::BadRequest, "Invalid article cursor"
  end
end
