require "application_system_test_case"

class ReadingTest < ApplicationSystemTestCase
  setup do
    @user = users(:one)
    sign_in_as(@user)
  end

  teardown do
    page.driver.browser.execute_cdp("Emulation.clearDeviceMetricsOverride")
  end

  test "mobile onboarding hands off to OPML import and reading the last item clears the list" do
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
    assert_no_button "Undo"
    assert_no_text "Reading desk"
    assert_no_field "Search articles"
    assert_no_link "Imported story"
    assert_no_horizontal_overflow

    assert_equal "read", @user.articles.find_by!(title: "Imported story").status
  end

  test "desktop list paginates articles and video without a toolbar" do
    set_viewport(1280)
    feed = feeds(:one)
    feed.articles.insert_all!(51.times.map do |index|
      { user_id: @user.id, title: "Guide #{index}", url: "https://example.com/guide/#{index}",
        description: "Detailed notes", status: "unread", published_at: 2.hours.ago }
    end)
    video_feed = @user.feeds.create!(name: "Channel", url: "https://example.com/channel", generator: "youtube")
    video = video_feed.articles.create!(
      user: @user, title: "Guide video", url: "https://www.youtube.com/watch?v=guide", published_at: 1.hour.ago
    )

    visit articles_path
    assert_link video.title
    assert_no_field "Search articles"
    assert_no_selector "nav[aria-label='Article density'], nav[aria-label='Article status filter']"
    assert_selector "#article_#{video.id}", text: "YouTube"
    assert_text "Detailed notes"
    click_link "Older articles"
    assert_link "Guide 0"
    assert_no_horizontal_overflow
  end

  test "keyboard navigation opens an article and back returns to the list" do
    set_viewport(1280)
    feed = feeds(:one)
    newest = create_story(feed, "Report newest", 1.hour.ago)
    middle = create_story(feed, "Report middle", 2.hours.ago)
    create_story(feed, "Report oldest", 4.hours.ago)

    visit articles_path(view: "all")
    find_link(newest.title).send_keys(:arrow_down)
    assert_selector "[data-reading-link]:focus", text: middle.title
    page.driver.browser.action.send_keys(:enter).perform

    assert_current_path article_path(middle, list: "articles", view: "all")
    assert_selector "h1", text: middle.title
    assert_no_selector "nav[aria-label='Adjacent articles']"
    click_link "Back to articles"
    assert_current_path articles_path(view: "all")
    assert_link middle.title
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
