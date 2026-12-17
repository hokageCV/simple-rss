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

  private

  def rendered_article_ids
    css_select("[id^=article_]").filter_map { |element| element["id"][/\Aarticle_(\d+)\z/, 1]&.to_i }
  end
end
