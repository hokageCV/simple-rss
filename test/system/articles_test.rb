require "application_system_test_case"

class ArticlesTest < ApplicationSystemTestCase
  setup do
    @user = users(:one)
    @article = articles(:one)
    sign_in_as(@user)
  end

  test "opening an unread article from the index" do
    visit articles_path

    assert_selector "h1", exact_text: "Articles"
    assert_selector article_selector
    assert_no_selector article_selector(articles(:two))
    click_link @article.title, href: article_path(@article, list: "articles")

    assert_current_path article_path(@article, list: "articles")
    assert_link @article.title, href: @article.url
    assert_link @article.feed.name, href: feed_path(@article.feed)
  end

  test "creating an article from the index" do
    visit articles_path
    click_link "New article"

    select @article.feed.name, from: "article_feed_id"
    fill_in "Title", with: "A manually added article"
    fill_in "Url", with: "https://example.test/manual"
    fill_in "Published at", with: @article.published_at
    fill_in "Status", with: "read"
    click_button "Create Article"

    assert_text "Article was successfully created."
    created = @user.articles.find_by!(url: "https://example.test/manual")
    assert_current_path article_path(created)
    assert_link "A manually added article", href: created.url
    assert_equal @article.feed, created.feed
  end

  test "editing an article using its edit page" do
    visit edit_article_path(@article)
    assert_selector "h1", exact_text: "Edit Article"
    fill_in "Title", with: "Revised article title"
    click_button "Update Article"

    assert_text "Article was successfully updated."
    assert_current_path article_path(@article)
    assert_link "Revised article title", href: @article.url
    assert_equal "Revised article title", @article.reload.title
  end

  test "toggling read status in both directions updates the article and source link" do
    give_article_long_content
    visit article_path(@article)

    assert_article_status "Unread"
    assert_selector "#{article_selector} h1 a[target='_blank']"
    header_height = find("#{article_selector} header").native.rect.height
    click_button "Mark as read"

    assert_article_status "Read"
    assert_no_selector "#{article_selector} h1 a[target]"
    assert_no_button "Undo"
    assert_equal header_height, find("#{article_selector} header").native.rect.height
    assert_equal "read", @article.reload.status
    click_button "Mark as unread"

    assert_article_status "Unread"
    assert_selector "#{article_selector} h1 a[target='_blank']"
    assert_equal header_height, find("#{article_selector} header").native.rect.height
    assert_equal "unread", @article.reload.status
  end

  test "scrolling to the bottom marks the article as read" do
    give_article_long_content
    visit article_path(@article)
    assert_article_status "Unread"

    page.scroll_to(find("#{article_selector} [data-scroll-tracker-target='sentinel']"), align: :bottom)

    assert_selector "#{article_selector}[data-status='read']"
    assert_button "Mark as unread"
    assert_equal "read", @article.reload.status
    assert_no_button "Undo"
    click_button "Mark as unread"
    assert_article_status "Unread"
    assert_equal "unread", @article.reload.status
  end

  test "home shows only recent unread articles from the signed-in user's active feeds" do
    recent = create_article("Recent unread article")
    older = create_article("Older unread article", published_at: 5.weeks.ago)
    read = create_article("Recent read article", status: "read")
    paused_feed = @user.feeds.create!(name: "Paused feed", url: "https://example.test/paused", is_paused: true)
    paused = create_article("Unread article in a paused feed", feed: paused_feed)
    other_users = articles(:two)
    other_users.update!(status: "unread", published_at: Time.current)

    visit root_path

    assert_text "Recent Articles"
    assert_link recent.title, href: article_path(recent, list: "home")
    [ older, read, paused, other_users ].each do |article|
      assert_no_selector article_selector(article)
    end
  end

  test "marking an article as read from home removes it from the list" do
    recent = create_article("Unread article on home")
    visit root_path

    within article_selector(recent) do
      click_button "Mark as read"
    end

    assert_no_selector article_selector(recent), visible: :all
    assert_equal "read", recent.reload.status
  end

  test "returning to home removes articles marked read elsewhere" do
    stale = create_article("Article marked read elsewhere")
    remaining = create_article("Still unread")
    visit root_path
    assert_link stale.title, href: article_path(stale, list: "home")
    wait_for_controller("stale-article-cleaner")

    stale.mark_as_read!
    page.execute_script("document.dispatchEvent(new Event('visibilitychange'))")

    assert_no_selector article_selector(stale), visible: :all
    assert_link remaining.title, href: article_path(remaining, list: "home")
  end

  test "summarizing without an API key shows a link to the profile" do
    @article.update!(content: "<p>Article to summarize</p>", status: "read")
    visit article_path(@article)
    wait_for_controller("handle-summary")
    click_button "Summarize"

    assert_text "Please add an API key first!"
    assert_link "profile page", href: profile_user_path(@user)
    assert_empty @article.reload.summary
  end

  test "summarizing an article replaces the button with the saved summary" do
    previous_instructions = ENV["SUMMARIZE_INSTRUCTIONS"]
    ENV["SUMMARIZE_INSTRUCTIONS"] = "Summarize the article."
    @user.update!(provider: "openai", model: "gpt-6-luna", api_key: "system-test-key")
    @article.update!(content: "<p>Article to summarize</p>", status: "read")
    summary = "A short summary from the mocked provider."
    request = stub_openai_response(model: @user.model, api_key: "system-test-key", content: summary)
      .with { |request| !JSON.parse(request.body).key?("temperature") }

    visit article_path(@article)
    wait_for_controller("handle-summary")
    click_button "Summarize"

    assert_selector "#summary_article_#{@article.id}", exact_text: summary
    assert_no_button "Summarize"
    assert_button "Read Aloud"
    assert_requested request, times: 1
    assert_includes @article.reload.summary, summary

    event = RubyLLM::Monitoring::Event.find_by!(name: "chat.ruby_llm", provider: "openai", model: @user.model)
    assert_equal @user.id, event.payload.dig("metadata", "user_id")
    assert_equal 20, event.input_tokens
    assert_equal 10, event.output_tokens
    assert_operator event.cost, :>, 0
  ensure
    ENV["SUMMARIZE_INSTRUCTIONS"] = previous_instructions
  end

  test "summarizing an article reports a rejected API key" do
    previous_instructions = ENV["SUMMARIZE_INSTRUCTIONS"]
    ENV["SUMMARIZE_INSTRUCTIONS"] = "Summarize the article."
    @user.update!(provider: "openai", model: "gpt-4o-mini", api_key: "rejected-test-key")
    @article.update!(content: "<p>Article to summarize</p>", status: "read")
    stub_request(:post, "https://api.openai.com/v1/responses")
      .with(headers: { "Authorization" => "Bearer rejected-test-key" })
      .to_return(status: 401, headers: { "Content-Type" => "application/json" },
        body: { error: { message: "Incorrect API key provided", code: "invalid_api_key" } }.to_json)

    visit article_path(@article)
    wait_for_controller("handle-summary")
    click_button "Summarize"

    assert_selector "#alert", exact_text: "Invalid API Key."
    assert_empty @article.reload.summary
  ensure
    ENV["SUMMARIZE_INSTRUCTIONS"] = previous_instructions
  end

  test "reading a summary aloud supports pause and resume" do
    @article.update!(content: "<p>Full story</p>", summary: "<p>Summary for speech</p>", status: "read")
    visit article_path(@article)
    wait_for_controller("read")
    page.execute_script(<<~JS)
      window.spokenSummary = null
      Object.assign(window.speechSynthesis, {
        cancel() {},
        speak(utterance) { window.spokenSummary = utterance.text },
        pause() {},
        resume() {}
      })
    JS

    click_button "Read Aloud"
    assert_button "⏸"
    assert_equal "Summary for speech", page.evaluate_script("window.spokenSummary")
    click_button "⏸"
    assert_button "▶"
    click_button "▶"
    assert_button "⏸"
  end

  test "saving to Raindrop creates a bookmark and marks the article read" do
    request = stub_raindrop(status: 201)
    give_article_long_content
    visit article_path(@article)
    wait_for_controller("raindrop-save")
    click_button "Save to Raindrop"

    assert_selector "#{article_selector} span", exact_text: "Saved to Raindrop ✓"
    assert_button "Mark as unread"
    assert_article_status "Read"
    assert_requested request, times: 1
    assert_equal "read", @article.reload.status
  end

  test "a failed Raindrop save restores the save button and unread status" do
    request = stub_raindrop(status: 429)
    give_article_long_content
    visit article_path(@article)
    wait_for_controller("raindrop-save")
    button = find_button("Save to Raindrop")
    button.execute_script("this.dataset.originalSaveButton = 'true'")
    button.click

    assert_no_selector "button[data-original-save-button]", visible: :all
    assert_button "Save to Raindrop", disabled: false
    assert_button "Mark as read"
    assert_article_status "Unread"
    assert_requested request, times: 1
    assert_equal "unread", @article.reload.status
  end

  private
    def article_selector(article = @article)
      "#article_#{article.id}"
    end

    def assert_article_status(status)
      assert_selector "#status_text_article_#{@article.id}", exact_text: status
    end

    def give_article_long_content
      @article.update!(content: "<p>#{'Article text<br>' * 150}</p>")
    end

    def create_article(title, **attributes)
      @user.articles.create!({
        feed: @article.feed,
        title: title,
        url: "https://example.test/#{title.parameterize}",
        published_at: Time.current,
        status: "unread"
      }.merge(attributes))
    end

    def stub_raindrop(status:)
      @user.external_accounts.create!(provider: "raindrop", access_token: "test-token", connected_at: Time.current)
      stub_request(:post, "https://api.raindrop.io/rest/v1/raindrop")
        .with(headers: { "Authorization" => "Bearer test-token" }, body: { link: @article.url, title: @article.title })
        .to_return(status: status, headers: { "Content-Type" => "application/json" }, body: "{}")
    end

    def wait_for_controller(identifier)
      Selenium::WebDriver::Wait.new(timeout: Capybara.default_max_wait_time).until do
        page.evaluate_script(<<~JS, identifier)
          ((identifier) => {
            const element = document.querySelector(`[data-controller~="${identifier}"]`)
            return !!(element && window.Stimulus?.getControllerForElementAndIdentifier(element, identifier))
          })(arguments[0])
        JS
      end
    end
end
