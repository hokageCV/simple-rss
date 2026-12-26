require "application_system_test_case"

class ResponsiveLayoutTest < ApplicationSystemTestCase
  setup do
    @user = users(:one)
    sign_in_as(@user)
  end

  teardown do
    page.driver.browser.execute_cdp("Emulation.clearDeviceMetricsOverride")
  end

  test "management pages fit the mobile and desktop viewports" do
    feed = feeds(:one)
    feed.update!(name: "LongFeedName" * 10, url: "https://example.com/#{"long-segment" * 12}", generator: "substack")
    folder = @user.folders.create!(name: "Reading List")
    folder.feed_folders.create!(feed: feed, user: @user)
    @user.update!(
      name: "LongProfileName" * 8, email_address: "#{"long" * 15}@example.com",
      api_key: "sk-system-test", model: "long-model-name" * 10
    )
    article = articles(:one)
    paths = [
      feeds_path, feed_path(feed), new_feed_path, edit_feed_path(feed), share_feeds_path,
      folders_path, folder_path(folder), new_folder_path, edit_folder_path(folder),
      new_article_path, edit_article_path(article),
      profile_user_path(@user)
    ]

    [ 375, 1280 ].each do |width|
      set_viewport(width)
      measurements = paths.to_h do |path|
        visit path
        assert_current_path path
        assert_selector "main h1"
        assert_checked_field "folder_feed_#{feed.id}" if path == edit_folder_path(folder)
        if path == feed_path(feed)
          position = find("#article-list").native.rect.y
          find("summary", text: "More actions").click
          assert_button "Fetch All"
          assert_equal position, find("#article-list").native.rect.y
          find("summary", text: "More actions").send_keys(:escape)
          assert_no_button "Fetch All"
          find("summary", text: "More actions").click
          assert_button "Fetch All"
          find("#feed-details-status").click
          assert_no_button "Fetch All"
          assert_equal position, find("#article-list").native.rect.y
        end
        if path == edit_feed_path(feed)
          find("summary", text: "Advanced settings").send_keys(:space)
          assert_field "Fetch interval (days)"
        end
        page_widths = page.evaluate_script(<<~JS)
          (() => {
            const root = document.documentElement
            const main = document.querySelector('main')
            return [window.innerWidth, root.scrollWidth - root.clientWidth, main.scrollWidth - main.clientWidth]
          })()
        JS
        [ path, page_widths ]
      end

      assert_equal paths.index_with { [ width, 0, 0 ] }, measurements
    end
  end

  test "share actions stay in view while scrolling a long list at both widths" do
    24.times do |index|
      @user.feeds.create!(name: "Subscription #{index}", url: "https://example.com/#{index}")
    end

    [ 375, 1280 ].each do |width|
      set_viewport(width)
      visit share_feeds_path
      assert_button "Get Links", disabled: true
      assert_selector "html:not([data-turbo-preview])", visible: :all
      assert_share_bar_in_view
      page.execute_script("window.scrollTo(0, 500)")
      assert_share_bar_in_view
    end
  end

  test "mobile navigation opens from the keyboard and returns focus when dismissed" do
    set_viewport(375)
    visit new_feed_path

    browser = page.driver.browser
    browser.action.send_keys(:tab).perform
    assert_selector "a[href='#main-content']:focus", text: "Skip to content"
    browser.action.send_keys(:enter).perform
    assert_selector "main:focus"

    assert_link "Profile & settings", href: profile_user_path(@user)
    assert_no_selector "nav[aria-label='Main navigation']"
    find_button("Menu").send_keys(:enter)
    assert_selector "button[aria-controls='mobile-navigation'][aria-expanded='true']", visible: :all
    assert_selector "#mobile-navigation[open] button:focus", text: "Close"

    browser.action.send_keys(:tab).perform
    assert_selector "#mobile-navigation a:focus", text: "Home"
    within "#mobile-navigation" do
      assert_selector "a[aria-current='location']", text: "Feeds"
      assert_link "Folders"
      assert_link "Articles"
      assert_link "Profile & settings"
      assert_button "Logout"
    end

    browser.action.send_keys(:escape).perform
    assert_no_selector "#mobile-navigation[open]"
    assert_selector "button[aria-expanded='false']:focus", text: "Menu"

    find_button("Menu").send_keys(:space)
    assert_selector "#mobile-navigation[open]"
    browser.action.move_to_location(350, 250).click.perform
    assert_no_selector "#mobile-navigation[open]"

    click_button "Menu"
    within "#mobile-navigation" do
      click_link "Profile & settings"
    end
    assert_current_path profile_user_path(@user)
    assert_no_selector "#mobile-navigation[open]"
    assert_selector "header a[aria-current='page']", text: "Profile & settings"
    click_button "Menu"
    assert_selector "#mobile-navigation a[aria-current='page']", text: "Profile & settings"

    set_viewport(1280)
    assert_no_selector "#mobile-navigation[open]", visible: :all
    assert_selector "aside a[aria-current='page']", text: "Profile & settings"
  end

  test "desktop navigation keeps accessible names when collapsed" do
    set_viewport(1280)
    visit feeds_path

    assert_no_button "Menu"
    assert_selector "aside a[aria-current='page']", text: "Feeds"
    assert_link "Profile & settings", href: profile_user_path(@user)
    find_button("Collapse sidebar").send_keys(:space)
    assert_selector "aside[data-collapsed='true'] button[aria-pressed='true']"

    within "aside nav" do
      assert_equal "Feeds", find("a[href='#{feeds_path}']").native.accessible_name
      assert_equal "Profile & settings", find("a[href='#{profile_user_path(@user)}']").native.accessible_name
      assert_equal "Logout", find("button").native.accessible_name
    end

    visit profile_user_path(@user)
    assert_selector "aside[data-collapsed='true'] a[aria-current='page'][href='#{profile_user_path(@user)}']"
    find_button("Collapse sidebar").send_keys(:enter)
    assert_selector "aside[data-collapsed='false'] button[aria-pressed='false']"
  end

  private

  def assert_share_bar_in_view
    assert page.evaluate_script(<<~JS)
      (() => {
        const bar = document.querySelector("[data-share-action]").getBoundingClientRect()
        return bar.top >= 0 && bar.bottom <= window.innerHeight
      })()
    JS
  end

  def set_viewport(width)
    page.driver.browser.execute_cdp(
      "Emulation.setDeviceMetricsOverride", width: width, height: 850, deviceScaleFactor: 1, mobile: false
    )
  end
end
