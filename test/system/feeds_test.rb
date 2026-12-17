require "application_system_test_case"

class FeedsTest < ApplicationSystemTestCase
  FEED_URL = "https://www.chaitanyavaru.com/rss.xml"
  SECOND_FEED_URL = "https://www.seangoedecke.com/rss.xml"
  FEED_NAME = "Example feed"

  setup do
    @feed = feeds(:one)
    @feed.update!(name: FEED_NAME)
    feeds(:two).update!(name: "Other user's feed")
    sign_in_as
  end

  test "lists the signed-in user's feed and opens its unread articles" do
    visit feeds_path

    assert_selector "h1", text: "Feeds", exact_text: true
    assert_text "1 subscriptions"
    assert_no_link "Other user's feed"
    within "#feeds" do
      assert_text "1 unread"
      click_link FEED_NAME
    end

    assert_current_path feed_path(@feed)
    assert_selector "h2", text: FEED_NAME
    assert_link articles(:one).title, href: article_path(articles(:one))
  end

  test "subscribes to an RSS feed and displays its first article" do
    stub_feed(FEED_URL, title: "Chaitanya's RSS", article: "First RSS article")
    visit feeds_path
    click_link "New Feed"
    fill_in "feed_url", with: " #{FEED_URL} "
    click_button "Create Feed"

    assert_text "Feed was successfully created."
    assert_selector "h2", text: "Chaitanya's RSS"
    assert_link "First RSS article"
    subscription = users(:one).feeds.find_by!(url: FEED_URL)
    assert_current_path feed_path(subscription)
    assert_requested :get, FEED_URL, times: 1
  end

  test "edits the feed URL and preferences" do
    visit feed_path(@feed)
    click_link "Edit"

    assert_selector "h1", text: "Edit Feed"
    fill_in "feed_url", with: FEED_URL
    select "Substack", from: "Generator"
    fill_in "Fetch interval (days)", with: 7
    check "Skip summarization"
    click_button "Update Feed"

    assert_text "Feed was successfully updated."
    click_link "Edit"
    assert_field "feed_url", with: FEED_URL
    assert_select "Generator", selected: "Substack"
    assert_field "Fetch interval (days)", with: "7"
    assert_checked_field "Skip summarization"
  end

  test "rejects a blank URL and preserves the entered preferences" do
    # The controller tries to fetch before validating the submitted URL.
    stub_request(:get, %r{\Ahttp://(:80)?/\z}).to_raise(SocketError)
    visit new_feed_path
    check "Skip summarization"
    click_button "Create Feed"

    assert_selector "h1", text: "New Feed"
    assert_text "prohibited this feed from being saved"
    assert_text "can't be blank"
    assert_checked_field "Skip summarization"
    assert_equal 1, users(:one).feeds.count
  end

  test "rejects a second subscription to the same URL" do
    @feed.update!(url: FEED_URL)
    stub_feed(FEED_URL)
    visit new_feed_path
    fill_in "feed_url", with: FEED_URL
    click_button "Create Feed"

    assert_text "Feed with this URL already exists."
    assert_field "feed_url", with: FEED_URL
    assert_equal [ @feed.id ], users(:one).feeds.where(url: FEED_URL).ids
  end

  test "fetches latest articles on the feed page" do
    @feed.update!(url: FEED_URL)
    stub_feed(FEED_URL, article: "Newly published article")
    visit feed_path(@feed)
    click_button "Fetch Latest"

    assert_link "Newly published article"
    assert_link articles(:one).title
    assert_current_path feed_path(@feed)
    assert_requested :get, FEED_URL, times: 1
  end

  test "fetches archived articles with Fetch All after Fetch Latest cached the same response" do
    @feed.update!(url: FEED_URL, etag: '"previous"')
    archive = <<~XML
        <rss version="2.0">
          <channel>
            <title>#{FEED_NAME}</title>
            <link>#{FEED_URL}</link>
            <description>Archive</description>
            <item>
              <title>Archived RSS article</title>
              <link>https://www.chaitanyavaru.com/archived</link>
              <guid>https://www.chaitanyavaru.com/archived</guid>
              <description>From the archive</description>
              <pubDate>Sun, 05 Jan 2020 20:40:20 GMT</pubDate>
            </item>
          </channel>
        </rss>
    XML
    latest = stub_request(:get, FEED_URL).with(headers: { "If-None-Match" => '"previous"' }).to_return(
      headers: { "Content-Type" => "application/rss+xml", "ETag" => '"archive"' }, body: archive
    )
    archive_request = stub_request(:get, FEED_URL).with do |request|
      !request.headers.key?("If-None-Match") && !request.headers.key?("If-Modified-Since")
    end.to_return(
      headers: { "Content-Type" => "application/rss+xml", "ETag" => '"archive"' }, body: archive
    )
    visit feed_path(@feed)
    click_button "Fetch Latest"
    assert_text "No new articles."
    assert_no_link "Archived RSS article"

    click_button "Fetch All"

    assert_link "Archived RSS article"
    assert_requested latest, times: 1
    assert_requested archive_request, times: 1
  end

  test "an unchanged response leaves the existing article list in place" do
    @feed.update!(url: FEED_URL, etag: '"unchanged"')
    request = stub_request(:get, FEED_URL).with(headers: { "If-None-Match" => '"unchanged"' }).to_return(status: 304)
    visit feed_path(@feed)
    page.execute_script "document.querySelector('#article-list').dataset.kept = 'true'"

    click_button "Fetch Latest"

    assert_text "No new articles."
    assert_selector "#article-list[data-kept] a", text: articles(:one).title
    assert_requested request, times: 1
  end

  test "retains existing articles when Fetch Latest gets an HTTP error" do
    @feed.update!(url: FEED_URL, content_hash: "previous-hash")
    stub_request(:get, FEED_URL).to_return(status: 503)
    visit feed_path(@feed)
    page.execute_script <<~JS
      document.addEventListener("turbo:submit-end", () => {
        document.body.dataset.feedFetchFinished = "true"
      }, { once: true })
    JS
    click_button "Fetch Latest"

    assert_selector "body[data-feed-fetch-finished='true']"
    assert_link articles(:one).title, href: article_path(articles(:one))
    assert_requested :get, FEED_URL, times: 1
    assert_equal "previous-hash", @feed.reload.content_hash
  end

  test "refreshes active feeds from Home and skips paused feeds" do
    other_subscription = users(:two).feeds.create!(name: "Other subscription", url: FEED_URL)
    @feed.update!(url: FEED_URL)
    users(:one).feeds.create!(name: "Paused subscription", url: SECOND_FEED_URL, is_paused: true)
    stub_feed(FEED_URL, article: "Article from Home refresh")
    stub_feed(SECOND_FEED_URL, article: "Article in paused feed")
    visit root_path
    click_button "Refresh"

    assert_current_path home_index_path
    assert_link "Article from Home refresh"
    assert @feed.articles.exists?(title: "Article from Home refresh")
    assert_nil other_subscription.reload.last_refreshed_at
    assert_requested :get, FEED_URL, times: 1
    assert_not_requested :get, SECOND_FEED_URL
  end

  test "home skips feeds whose refresh interval has not elapsed" do
    @feed.update!(url: FEED_URL, fetch_interval: 7, last_refreshed_at: Time.current)
    stub_feed(FEED_URL)
    visit root_path
    click_button "Refresh"

    assert_current_path home_index_path
    assert_not_requested :get, FEED_URL
  end

  test "shares selected feed links and can copy the generated text" do
    @feed.update!(url: FEED_URL)
    users(:one).feeds.create!(name: "Second subscription", url: SECOND_FEED_URL)
    visit feeds_path
    click_link "Share"

    assert_selector "h1", text: "Share Feeds"
    assert_no_text "Other user's feed"
    click_button "Get Links"
    output_selector = "textarea[data-share-links-target='output']"
    assert_no_selector output_selector

    check "Select All"
    click_button "Get Links"
    assert_equal [ FEED_URL, SECOND_FEED_URL ].join("\n"), find(output_selector).value

    uncheck "Select All"
    find("input[data-share-links-target='checkbox'][value='#{FEED_URL}']").check
    click_button "Get Links"
    assert_equal FEED_URL, find(output_selector).value

    page.execute_script <<~JS
      Object.defineProperty(navigator, "clipboard", {
        value: { writeText: (text) => { window.copiedFeedLinks = text; return Promise.resolve(); } }
      })
    JS
    click_button "Copy"
    assert_button "Copied!"
    assert_equal FEED_URL, page.evaluate_script("window.copiedFeedLinks")
  end

  test "pauses a feed and moves it back to the active list when resumed" do
    visit feed_path(@feed)
    click_button "Pause"

    assert_button "Resume"
    visit feeds_path
    within "#feeds" do
      assert_no_link FEED_NAME
    end
    within "details", text: "Paused Feeds" do
      click_link FEED_NAME
    end
    click_button "Resume"

    assert_button "Pause", exact: true
    visit feeds_path
    within "#feeds" do
      assert_link FEED_NAME
    end
    assert_no_selector "summary", text: "Paused Feeds"
  end

  test "cancels deletion and then confirms it through the Turbo dialog" do
    visit feed_path(@feed)
    click_button "Delete"
    within "dialog#turbo-confirm-dialog[open]" do
      assert_text "Sure to delete this feed?"
      click_button "Cancel"
    end

    assert_no_selector "dialog[open]"
    assert_current_path feed_path(@feed)
    assert_link articles(:one).title

    click_button "Delete"
    within "dialog#turbo-confirm-dialog[open]" do
      click_button "Confirm"
    end

    assert_current_path feeds_path
    assert_text "Feed was successfully destroyed."
    assert_no_link FEED_NAME
    refute Feed.exists?(@feed.id)
  end
end
