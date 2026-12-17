require "test_helper"

class RefreshFeedServiceTest < ActiveSupport::TestCase
  test "retains the previous validators when article insertion fails" do
    feed = feeds(:one)
    last_refreshed_at = 1.day.ago.change(usec: 0)
    feed.update!(etag: '"old"', content_hash: "old", last_refreshed_at:)
    article = { title: "New article", url: nil, published_at: 1.hour.ago }
    response = { status: 200, etag: '"new"', content_hash: "new", feed_data: { articles: [ article ] } }

    assert_equal :failed, RefreshFeedService.new(feed).save(response)
    assert_equal [ '"old"', "old", last_refreshed_at ], feed.reload.values_at(:etag, :content_hash, :last_refreshed_at)

    article[:url] = "https://example.com/retry"
    assert_equal :updated, RefreshFeedService.new(feed).save(response)
    assert feed.articles.exists?(url: article[:url])
    assert_equal "new", feed.reload.content_hash
  end
end
