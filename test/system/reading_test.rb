require "application_system_test_case"

class ReadingTest < ApplicationSystemTestCase
  setup do
    @user = users(:one)
    sign_in_as(@user)
  end

  teardown do
    page.driver.browser.execute_cdp("Emulation.clearDeviceMetricsOverride")
  end

  test "mobile onboarding hands off to OPML import and the last unread item can be restored" do
    set_viewport(375)
    @user.feeds.destroy_all
    visit root_path

    assert_selector "h2", text: "Build your reading list"
    assert_link "Add Feed", href: new_feed_path
    assert_no_text "You’re caught up"
    click_link "Import OPML"
    assert_current_path profile_user_path(@user)
    assert_equal "#import-opml", page.evaluate_script("window.location.hash")
    assert_selector "#import-opml"

    stub_feed("https://cassidoo.co/rss.xml", title: "Imported feed", article: "Imported story")
    attach_file "opml_file", Rails.root.join("test/fixtures/files/profile_subscriptions.opml")
    click_button "Import"
    assert_field "opml_file", with: ""
    visit root_path
    assert_link "Imported story"
    assert_no_text "Build your reading list"

    click_button "Mark as read"
    assert_text "You’re caught up"
    assert_selector "button:focus", text: "Undo"
    assert_no_link "Imported story"
    assert_no_horizontal_overflow

    click_button "Undo"
    assert_link "Imported story"
    assert_no_text "You’re caught up"
    assert_equal "unread", @user.articles.find_by!(title: "Imported story").status
    assert_no_horizontal_overflow
  end

  test "desktop filters, search, pagination and compact mode keep read articles and video visible" do
    set_viewport(1280)
    feed = feeds(:one)
    feed.articles.insert_all!(51.times.map do |index|
      { user_id: @user.id, title: "Guide #{index}", url: "https://example.com/guide/#{index}",
        description: "Detailed notes", status: "read", published_at: 2.hours.ago }
    end)
    video_feed = @user.feeds.create!(name: "Channel", url: "https://example.com/channel", generator: "youtube")
    video = video_feed.articles.create!(
      user: @user, title: "Guide video", url: "https://www.youtube.com/watch?v=guide", published_at: 1.hour.ago
    )

    visit articles_path
    assert_link video.title
    assert_no_link "Guide 0"
    click_link "All", exact: true
    assert_current_path articles_path(view: "all")
    compact_path = articles_path(density: "compact", view: "all")
    click_link "Compact", href: compact_path
    assert_current_path compact_path
    assert_selector "nav[aria-label='Article density'] a[aria-current='page']", text: "Compact"
    fill_in "Search articles", with: "GUIDE"
    click_button "Search"

    assert_selector "#article_#{video.id}[data-density='compact']", text: "YouTube"
    assert_selector "[data-reading-item][data-status='read']", text: "Read"
    assert_no_text "Detailed notes"
    click_link "Older articles"
    assert_selector "[data-reading-item]", count: 2
    assert_field "Search articles", with: "GUIDE"
    assert_selector "nav[aria-label='Article density'] a[aria-current='page']", text: "Compact"
    assert_selector "nav[aria-label='Article status filter'] a[aria-current='page']", text: "All"
    click_link "Comfortable"
    assert_text "Detailed notes"
    assert_no_horizontal_overflow

    fill_in "Search articles", with: "No matches at all"
    click_button "Search"
    assert_text "No matching articles"
    assert_no_text "You’re caught up"
  end

  test "keyboard navigation opens a result and detail keeps the matching next and previous articles" do
    set_viewport(1280)
    feed = feeds(:one)
    newest = create_story(feed, "Report newest", 1.hour.ago)
    middle = create_story(feed, "Report middle", 2.hours.ago)
    oldest = create_story(feed, "Report oldest", 4.hours.ago)
    create_story(feed, "Unrelated story", 3.hours.ago)

    visit articles_path(view: "all", q: "report")
    find_link(newest.title).send_keys(:arrow_down)
    assert_selector "[data-reading-link]:focus", text: middle.title
    page.driver.browser.action.send_keys(:enter).perform

    assert_current_path article_path(middle, list: "articles", q: "report", view: "all")
    assert_selector "h1", text: middle.title
    within "nav[aria-label='Adjacent articles']" do
      find("a", text: /Previous article/i).send_keys(:arrow_right)
      assert_selector "a:focus", text: oldest.title
    end
    page.driver.browser.action.send_keys(:enter).perform
    assert_selector "h1", text: oldest.title
    assert_no_selector "nav[aria-label='Adjacent articles'] a", text: /Next article/i
    click_link "Back to articles"
    assert_field "Search articles", with: "report"
    assert_link middle.title
    assert_no_link "Unrelated story"
  end

  private

  def set_viewport(width)
    page.driver.browser.execute_cdp(
      "Emulation.setDeviceMetricsOverride", width: width, height: 850, deviceScaleFactor: 1, mobile: false
    )
  end

  def assert_no_horizontal_overflow
    assert_equal 0, page.evaluate_script("document.documentElement.scrollWidth - document.documentElement.clientWidth")
  end

  def create_story(feed, title, published_at)
    feed.articles.create!(
      user: @user, title: title, url: "https://example.com/#{title.parameterize}",
      published_at: published_at, status: "read", content: "<p>Story content</p>"
    )
  end
end
