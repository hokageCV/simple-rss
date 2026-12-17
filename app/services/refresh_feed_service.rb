class RefreshFeedService
  attr_reader :url

  def initialize(feed, include_all_articles: false)
    @feed = feed
    @url = feed.url
    @original_hash = feed.content_hash
    @include_all_articles = include_all_articles
  end

  def call
    save(fetch)
  end

  def fetch
    FetchFeedService.new(url, feed: @feed, force: @include_all_articles).call
  end

  def save(result, update_name: false)
    return :failed unless [ 200, 304 ].include?(result[:status])

    @feed.with_lock(requires_new: true) do
      # A response for a previous URL must not update this subscription.
      next :unchanged if @feed.url != url

      current_version = @feed.content_hash == @original_hash
      next :unchanged unless current_version || @include_all_articles

      if result[:status] == 304
        @feed.touch(:last_refreshed_at)
        next :unchanged
      end

      feed_data = result[:feed_data]
      inserted = SaveArticlesService.new(@feed, feed_data&.dig(:articles),
        include_all_articles: @include_all_articles).call

      if current_version
        @feed.name = feed_data[:name].presence || @feed.name if update_name && feed_data
        @feed.update!(
          etag: result[:etag],
          last_modified: result[:last_modified],
          content_hash: result[:content_hash],
          last_refreshed_at: Time.current
        )
      end

      inserted.positive? ? :updated : :unchanged
    end
  rescue ActiveRecord::ActiveRecordError => error
    Rails.logger.error "Error saving refresh for #{url}: #{error.message}"
    :failed
  end
end
