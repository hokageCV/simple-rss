require "test_helper"

class HomeControllerTest < ActionDispatch::IntegrationTest
  test "should get index" do
    sign_in_as(users(:one))
    get home_index_url
    assert_response :success
  end

  test "continues after the last displayed article even if it was marked read" do
    user = users(:one)
    feed = feeds(:one)
    published_at = 1.hour.ago
    articles = feed.articles.insert_all!(55.times.map do |index|
      { user_id: user.id, title: "Article #{index}", url: "https://example.com/home/#{index}", published_at: }
    end)
    ids = articles.rows.flatten.sort.reverse

    sign_in_as(user)
    get root_path

    assert_response :success
    assert_equal ids.first(50), rendered_article_ids
    frame = css_select("turbo-frame[src]").sole
    Article.find(ids[49]).mark_as_read!

    get frame["src"], headers: { "Turbo-Frame" => frame["id"] }

    assert_response :success
    assert_select "turbo-frame[id=?]", frame["id"]
    assert_equal ids.drop(50), rendered_article_ids
    assert_select "turbo-frame[src]", count: 0
  end

  test "search paginates all dates without including paused feeds or another account" do
    user = users(:one)
    feed = feeds(:one)
    published_at = 6.weeks.ago
    matching_ids = feed.articles.insert_all!(52.times.map do |index|
      { user_id: user.id, title: "Article #{index}", description: "Ruby_guide", url: "https://example.com/search/#{index}",
        status: "read", published_at: published_at }
    end).rows.flatten.sort.reverse
    feed.articles.create!(user: user, title: "Ruby guide", url: "https://example.com/not-matched")
    paused = user.feeds.create!(name: "Paused", url: "https://example.com/paused", is_paused: true)
    paused.articles.create!(user: user, title: "Ruby_guide", url: "https://example.com/paused/article")
    articles(:two).update!(title: "Ruby_guide", status: "read")
    Article.create!(user: user, feed: feeds(:two), title: "Ruby_guide", url: "https://example.com/mismatched")

    sign_in_as(user)
    get root_path, params: { view: "all", q: "RUBY_", density: "compact" }
    assert_response :success
    assert_equal matching_ids.first(50), rendered_article_ids

    older_link = css_select("a[data-reading-more]").sole["href"]
    assert_includes older_link, "density=compact"
    assert_includes older_link, "q=RUBY_"
    get older_link
    assert_response :success
    assert_equal matching_ids.drop(50), rendered_article_ids
  end

  private

  def rendered_article_ids
    css_select("[id^=article_]").filter_map { |element| element["id"][/\Aarticle_(\d+)\z/, 1]&.to_i }
  end
end
