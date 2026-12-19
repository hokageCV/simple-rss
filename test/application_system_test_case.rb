require "test_helper"
require "webmock"

ApplicationController.prepend_view_path Rails.root.join("test/views")

class ApplicationSystemTestCase < ActionDispatch::SystemTestCase
  include ActiveJob::TestHelper
  include WebMock::API

  driven_by :selenium, using: :headless_chrome, screen_size: [ 1400, 1400 ]

  setup do
    # Stimulus uses the real CSRF token for requests outside Turbo forms.
    @previous_forgery_protection = ApplicationController.allow_forgery_protection
    ApplicationController.allow_forgery_protection = true
    WebMock.enable!
    WebMock.disable_net_connect!(allow_localhost: true)
  end

  teardown do
    ApplicationController.allow_forgery_protection = @previous_forgery_protection
    WebMock.reset!
    WebMock.disable!
  end

  private
    def sign_in_as(user = users(:one))
      visit new_session_path
      fill_in "email_address", with: user.email_address
      fill_in "password", with: "password"
      click_button "Sign in"
      assert_current_path root_path
      assert_text "Recent Articles"
    end

    def stub_openai_response(model:, api_key:, content:)
      body = {
        model: model,
        status: "completed",
        output: [ { type: "message", role: "assistant", content: [ { type: "output_text", text: content } ] } ],
        usage: { input_tokens: 20, output_tokens: 10 }
      }

      stub_request(:post, "https://api.openai.com/v1/responses")
        .with(headers: { "Authorization" => "Bearer #{api_key}" }, body: hash_including("model" => model))
        .to_return(headers: { "Content-Type" => "application/json" }, body: body.to_json)
    end

    def stub_feed(url, title: "Example feed", article: "Example article")
      link = "#{URI(url).origin}/posts/#{article.parameterize}"
      rss = <<~XML
        <rss version="2.0">
          <channel>
            <title>#{CGI.escapeHTML(title)}</title>
            <link>#{URI(url).origin}</link>
            <description>Test publication</description>
            <item>
              <title>#{CGI.escapeHTML(article)}</title>
              <link>#{link}</link>
              <guid>#{link}</guid>
              <description>Article description</description>
              <pubDate>#{Time.current.rfc2822}</pubDate>
            </item>
          </channel>
        </rss>
      XML
      stub_request(:get, url).to_return(body: rss, headers: { "Content-Type" => "application/rss+xml" })
    end
end
