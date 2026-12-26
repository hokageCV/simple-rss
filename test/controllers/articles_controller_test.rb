require "test_helper"

class ArticlesControllerTest < ActionDispatch::IntegrationTest
  setup do
    @user = users(:one)
    sign_in_as(@user)
    @article = articles(:one)
    @other_article = articles(:two)
  end

  test "should get index" do
    get articles_url
    assert_response :success
  end

  test "index lists only unread articles and feeds owned by the current user" do
    @other_article.update!(status: "unread")
    mismatched = @user.articles.create!(
      feed: @other_article.feed, title: "Mismatched", url: "https://example.test/mismatched", published_at: Time.current
    )
    @user.articles.create!(
      feed: @article.feed, title: "Read", url: "https://example.test/read", published_at: Time.current, status: "read"
    )

    get articles_url
    assert_select "#articles #article_#{@article.id}"
    assert_select "#articles #article_#{@other_article.id}", count: 0
    assert_select "#articles #article_#{mismatched.id}", count: 0

    get articles_url(format: :json)
    assert_response :success
    assert_equal [ @article.id ], response.parsed_body.pluck("id")
  end

  test "new and edit forms only offer the current user's feeds" do
    [ new_article_url, edit_article_url(@article) ].each do |url|
      get url
      assert_response :success
      assert_select "select[name='article[feed_id]']" do
        assert_select "option[value='#{@article.feed_id}']"
        assert_select "option[value='#{@other_article.feed_id}']", count: 0
      end
      assert_select "[name='article[user_id]']", count: 0
    end
  end

  test "should create article for the current user regardless of submitted user id" do
    assert_difference("Article.count", 1) do
      post articles_url, params: {
        article: {
          feed_id: @article.feed_id, title: "New article", url: "http://example.com/new-article",
          user_id: @other_article.user_id
        }
      }
    end

    created = Article.find_by!(url: "http://example.com/new-article")
    assert_redirected_to article_url(created)
    assert_equal @user.id, created.user_id
    assert_equal @article.feed_id, created.feed_id
  end

  test "cannot create an article in another user's feed" do
    assert_no_difference("Article.count") do
      post articles_url, params: {
        article: { feed_id: @other_article.feed_id, title: "New article", url: "https://example.test/new" }
      }
    end

    assert_response :unprocessable_entity
    assert_select "select[name='article[feed_id]'] option[value='#{@other_article.feed_id}']", count: 0
  end

  test "should show article" do
    get article_url(@article)
    assert_response :success
  end

  test "should get edit" do
    get edit_article_url(@article)
    assert_response :success
  end

  test "should update article and accept an owned feed without changing the owner" do
    feed = @user.feeds.create!(name: "Another feed", url: "https://example.test/feed")
    patch article_url(@article), params: {
      article: { feed_id: feed.id, title: "Revised title", user_id: @other_article.user_id }
    }

    assert_redirected_to article_url(@article)
    assert_equal @user.id, @article.reload.user_id
    assert_equal feed.id, @article.feed_id
    assert_equal "Revised title", @article.title
  end

  test "cannot update an article to use another user's feed" do
    assert_no_changes -> { @article.reload.attributes } do
      patch article_url(@article, format: :json), params: {
        article: { feed_id: @other_article.feed_id, title: "Revised title" }
      }
      assert_response :unprocessable_entity
      assert response.parsed_body.key?("feed")
    end
  end

  test "partial updates retain the existing feed" do
    feed_id = @article.feed_id
    patch article_url(@article, format: :json), params: { article: { title: "Revised title" } }

    assert_response :success
    assert_equal feed_id, @article.reload.feed_id
    assert_equal "Revised title", @article.title
  end

  test "cannot access another user's article through member actions" do
    requests = [
      [ :get, article_url(@other_article) ],
      [ :get, article_url(@other_article, format: :json) ],
      [ :get, edit_article_url(@other_article) ],
      [ :patch, article_url(@other_article), { article: { title: "Revised title" } } ],
      [ :patch, toggle_status_article_url(@other_article) ],
      [ :post, summary_article_url(@other_article) ],
      [ :post, save_to_raindrop_article_url(@other_article) ],
      [ :delete, article_url(@other_article) ]
    ]

    assert_no_changes -> { @other_article.reload.attributes } do
      requests.each do |method, url, params|
        public_send(method, url, params: params)
        assert_redirected_to articles_url
        assert_equal "Article not found.", flash[:alert]
      end
    end
  end

  test "cannot access articles when article and feed owners differ" do
    @article.update!(feed_id: @other_article.feed_id)
    @other_article.update!(feed_id: feeds(:one).id)

    [ @article, @other_article ].each do |article|
      get article_url(article)
      assert_redirected_to articles_url
    end
  end

  test "read status only returns owned articles in owned feeds" do
    @article.update!(status: "read")
    mismatched = @user.articles.create!(
      feed: @other_article.feed, title: "Mismatched", url: "https://example.test/mismatched", status: "read"
    )

    get check_read_status_articles_url, params: { ids: [ @article.id, @other_article.id, mismatched.id ] }

    assert_response :success
    assert_equal [ @article.id ], response.parsed_body.fetch("read_ids")
  end

  test "should destroy article" do
    assert_difference("Article.count", -1) do
      delete article_url(@article)
    end

    assert_redirected_to articles_url
  end

  test "toggle_status stream re-renders title link without new-tab target when marked read" do
    @article.update!(content: "some content", status: "unread")
    patch toggle_status_article_url(@article), headers: { "Accept" => "text/vnd.turbo-stream.html" }

    assert_response :success
    assert_equal "read", @article.reload.status
    assert_match "title_link_article_#{@article.id}", response.body
    assert_no_match(/target="_blank"/, response.body)
  end

  test "explicit read actions can be retried without toggling back" do
    2.times do
      patch toggle_status_article_url(@article, format: :json), params: { status: "read" }
      assert_response :success
      assert_equal "read", response.parsed_body.fetch("status")
    end

    patch toggle_status_article_url(@article, format: :json), params: { status: "unread" }
    assert_equal "unread", @article.reload.status
  end

  test "detail neighbors keep the search context and skip another account's articles" do
    @article.update!(title: "Keyword middle", published_at: 3.days.ago, status: "read")
    newer = @user.articles.create!(feed: @article.feed, title: "Keyword newer", url: "https://example.com/newer", published_at: 5.hours.ago)
    older = @user.articles.create!(feed: @article.feed, title: "Keyword undated", url: "https://example.com/undated")
    @user.articles.create!(feed: @article.feed, title: "Unrelated", url: "https://example.com/unrelated", published_at: 4.days.ago)
    @other_article.update!(title: "Keyword other account", published_at: 3.hours.ago)

    get article_url(@article, list: "articles", q: "keyword")

    assert_response :success
    assert_select "nav[aria-label='Adjacent articles'] a" do |links|
      assert_equal [ newer, older ].map { |article| article_path(article, list: "articles", q: "keyword") },
        links.map { |link| link["href"] }
    end
  end

  test "article pagination includes undated articles at the end without duplicating them" do
    rows = @article.feed.articles.insert_all!(52.times.map do |index|
      { user_id: @user.id, title: "Undated #{index}", url: "https://example.com/undated/#{index}" }
    end)

    get articles_url
    older_link = css_select("a[data-reading-more]").sole["href"]
    get older_link

    assert_response :success
    rows.rows.flatten.sort.first(3).each do |id|
      assert_select "#article_#{id}"
    end
    assert_select "[data-reading-item]", count: 3
    assert_select "a[data-reading-more]", count: 0
  end
end
