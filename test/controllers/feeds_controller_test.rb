require "test_helper"

class FeedsControllerTest < ActionDispatch::IntegrationTest
  STUB_MUTEX = Mutex.new

  setup do
    @user = users(:one)
    sign_in_as(@user)
    @feed = feeds(:one)
  end

  test "should get index" do
    get feeds_url
    assert_response :success
  end

  test "searches and sorts owned feeds using only owned unread articles" do
    @feed.update!(name: "Zeta", url: "https://example.com/ruby-one", last_refreshed_at: 1.hour.ago)
    second = @user.feeds.create!(name: "Alpha Ruby", url: "https://example.com/two", last_refreshed_at: 1.day.ago)
    @user.feeds.create!(name: "Unrelated", url: "https://example.com/three")
    feeds(:two).update!(name: "Ruby other account")
    articles(:two).update!(feed: second)

    get feeds_url, params: { q: "RUBY", sort: "unread" }
    assert_response :success
    assert_select "#feeds > div", count: 2 do |rows|
      assert_equal [ "feed_#{@feed.id}", "feed_#{second.id}" ], rows.map { |row| row["id"] }
      assert_includes rows.last.text, "0 unread"
    end
    assert_select "#feeds", text: /Ruby other account/, count: 0

    get feeds_url, params: { q: "ruby", sort: "refreshed" }
    assert_select "#feeds > div:first-child#feed_#{@feed.id}"
    get feeds_url, params: { q: "ruby", sort: "name" }
    assert_select "#feeds > div:first-child#feed_#{second.id}"
  end

  test "should get new" do
    get new_feed_url
    assert_response :success
  end

  test "should create feed" do
    feed_data = {
      status: 200,
      feed_data: { name: "Ruby Weekly", url: "https://rubyweekly.com/feed", articles: [] },
      etag: nil,
      last_modified: nil,
      content_hash: "abc123"
    }

    stub_fetch_feed_service(feed_data) do
      assert_difference("Feed.count") do
        post feeds_url, params: { feed: { url: feed_data[:feed_data][:url], fetch_interval: 7, skip_summarization: "1" } }
      end
    end

    assert_redirected_to feed_url(Feed.last)
    assert_equal 7, Feed.last.fetch_interval
    assert Feed.last.skip_summarization?
  end

  test "should show feed" do
    get feed_url(@feed)
    assert_response :success
  end

  test "should get edit" do
    get edit_feed_url(@feed)
    assert_response :success
  end

  test "should update feed" do
    patch feed_url(@feed), params: { feed: { name: @feed.name, url: @feed.url, user_id: @feed.user_id } }
    assert_redirected_to feed_url(@feed)
  end

  test "changing the feed URL clears refresh metadata for the old source" do
    @feed.update!(etag: '"old"', last_modified: "Mon, 01 Jan 2024 12:00:00 GMT",
      content_hash: "old", last_refreshed_at: 1.hour.ago)

    patch feed_url(@feed), params: { feed: { url: "https://example.com/new-source" } }

    assert_redirected_to feed_url(@feed)
    assert_nil @feed.reload.last_refreshed_at
    assert_nil @feed.etag
    assert_nil @feed.last_modified
    assert_nil @feed.content_hash
  end

  test "should destroy feed" do
    assert_difference("Feed.count", -1) do
      delete feed_url(@feed)
    end

    assert_redirected_to feeds_url
  end

  private

  def stub_fetch_feed_service(feed_data)
    singleton = FetchFeedService.singleton_class
    result = Object.new
    result.define_singleton_method(:call) { feed_data }

    STUB_MUTEX.synchronize do
      singleton.define_method(:new) { |*| result }
      begin
        yield
      ensure
        singleton.remove_method(:new)
      end
    end
  end
end
