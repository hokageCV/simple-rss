require "application_system_test_case"
require "tmpdir"

class ProfileTest < ApplicationSystemTestCase
  FEED_URL = "https://cassidoo.co/rss.xml"
  OPENAI_MODEL = "gpt-4o-mini"
  OPENAI_KEY = "sk-system-test"

  setup do
    @user = users(:one)
    @browser = page.driver.browser
    sign_in_as(@user)
    visit profile_user_path(@user)
  end

  test "tests an AI key, saves the configuration, and removes it" do
    completion = stub_request(:post, "https://api.openai.com/v1/chat/completions")
      .with(headers: { "Authorization" => "Bearer #{OPENAI_KEY}" }, body: hash_including("model" => OPENAI_MODEL))
      .to_return(
        headers: { "Content-Type" => "application/json" },
        body: { model: OPENAI_MODEL, choices: [ { message: { role: "assistant", content: "ok" } } ] }.to_json
      )

    assert_text "No AI configuration saved"
    within "#api-key-form" do
      find("#model-select + .ts-wrapper .ts-control").click
      find("#model-select-ts-dropdown [data-value='#{OPENAI_MODEL}']").click
      assert_selector "#model-select + .ts-wrapper .item[data-value='#{OPENAI_MODEL}']"
      click_button "Test"
      assert_text "Please fill in provider, model, and API key."

      fill_in "user_api_key", with: OPENAI_KEY
      click_button "Test"
      assert_text "Connection successful"
      click_button "Save"
    end

    assert_requested completion
    assert_text "AI configuration saved."
    assert_text "Openai · #{OPENAI_MODEL}"
    assert_equal OPENAI_KEY, @user.reload.api_key

    click_button "Remove"

    assert_text "AI configuration removed."
    assert_text "No AI configuration saved"
    assert_nil @user.reload.api_key
    assert_nil @user.model
  end

  test "toggles article summaries and persists the preference" do
    assert_checked_field "user_summarize_articles", visible: :all

    find("label[for='user_summarize_articles']").click

    assert_text "Preferences saved."
    assert_unchecked_field "user_summarize_articles", visible: :all
    assert_not @user.reload.summarize_articles?
  end

  test "imports an OPML subscription and its article" do
    stub_feed(FEED_URL, title: "Imported newsletter", article: "Imported article")
    attach_file "opml_file", Rails.root.join("test/fixtures/files/profile_subscriptions.opml")
    click_button "Import"

    # The profile redirects back to itself without displaying the import result.
    assert_field "opml_file", with: ""
    feed = @user.feeds.find_by!(url: FEED_URL)
    assert_equal "Imported newsletter", feed.name
    assert feed.articles.exists?(title: "Imported article")
  end

  test "downloads an OPML file with the signed-in user's subscriptions" do
    feeds(:one).update!(url: FEED_URL)
    filename = "#{@user.name}_subscriptions.opml"

    Dir.mktmpdir("profile-opml-") do |directory|
      @browser.execute_cdp("Browser.setDownloadBehavior", behavior: "allow", downloadPath: directory)
      click_link "Export"

      download = File.join(directory, filename)
      Selenium::WebDriver::Wait.new(timeout: 5).until { File.file?(download) }
      opml = Nokogiri::XML(File.read(download)) { |config| config.strict }
      assert_equal @user.name, opml.at_xpath("/opml/head/ownerName").text
      assert_equal [ FEED_URL ], opml.xpath("/opml/body//outline/@xmlUrl").map(&:value)
    ensure
      @browser.execute_cdp("Browser.setDownloadBehavior", behavior: "default")
    end
  end

  test "clears only the signed-in user's old read articles" do
    old_read = articles(:one)
    old_read.update!(status: "read", created_at: 2.months.ago)
    old_unread = old_read.dup
    old_unread.update!(url: "https://example.com/old-unread", status: "unread", created_at: 2.months.ago)
    recent_read = old_read.dup
    recent_read.update!(url: "https://example.com/recent-read", created_at: 1.day.ago)
    other_read = articles(:two)
    other_read.update!(created_at: 2.months.ago)

    click_button "Clear"

    assert_text "Old read articles deleted."
    assert_not Article.exists?(old_read.id)
    assert Article.exists?(old_unread.id)
    assert Article.exists?(recent_read.id)
    assert Article.exists?(other_read.id)
  end

  test "refreshes active feeds even when their normal interval has not elapsed" do
    feed = feeds(:one)
    feed.update!(url: FEED_URL, fetch_interval: 7, last_refreshed_at: 1.hour.ago)
    substack = @user.feeds.create!(name: "Substack", url: "#{FEED_URL}?source=substack", generator: "substack")
    paused_url = "#{FEED_URL}?paused=1"
    @user.feeds.create!(name: "Paused newsletter", url: paused_url, is_paused: true)
    stub_feed(FEED_URL, article: "Newly refreshed article")
    stub_feed(substack.url, article: "Newly refreshed Substack article")
    paused_request = stub_request(:get, paused_url).to_return(status: 304)

    click_button "Refresh"

    assert_text "Feeds refreshed."
    assert feed.articles.exists?(title: "Newly refreshed article")
    assert substack.articles.exists?(title: "Newly refreshed Substack article")
    assert_not_requested paused_request
  end

  test "connects Raindrop from the OAuth callback and disconnects it in settings" do
    token_exchange = stub_request(:post, "https://raindrop.io/oauth/access_token")
      .with(body: hash_including("code" => "test-code", "grant_type" => "authorization_code"))
      .to_return(
        headers: { "Content-Type" => "application/json" },
        body: { access_token: "test-access-token", refresh_token: "test-refresh-token" }.to_json
      )

    assert_link "Connect", href: oauth_raindrop_connect_path
    visit oauth_raindrop_callback_path(code: "test-code")

    assert_text "Raindrop connected successfully"
    assert_button "Disconnect"
    assert_requested token_exchange
    assert @user.raindrop_connected?

    click_button "Disconnect"
    within "dialog[open]" do
      assert_text "Disconnect from Raindrop.io?"
      click_button "Confirm"
    end

    assert_text "Raindrop disconnected"
    assert_link "Connect", href: oauth_raindrop_connect_path
    assert_not @user.raindrop_connected?
  end
end
