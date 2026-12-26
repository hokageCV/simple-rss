require "application_system_test_case"

class FoldersTest < ApplicationSystemTestCase
  setup do
    @user = users(:one)
    sign_in_as(@user)
  end

  test "creates a folder from the folders list" do
    find("nav a[href='#{folders_path}']").click
    assert_selector "h1", text: "Folders", exact_text: true
    click_link "New Folder"

    fill_in "Name", with: "Reading List"
    click_button "Create Folder"

    assert_current_path folders_path
    assert_text "Folder created successfully."
    within "#folders" do
      click_link "Reading List"
    end
    assert_selector "h1", text: "Reading List", exact_text: true
    assert_text "No feeds in this folder"
  end

  test "adds and removes a feed from a folder" do
    folder = @user.folders.create!(name: "Reading List")
    feed = feeds(:one)
    feed.update!(name: "A searchable subscription", last_refreshed_at: 2.hours.ago)
    second = @user.feeds.create!(name: "Second subscription", url: "https://example.com/second")
    article = articles(:one)
    article.update!(title: "Folder membership article", published_at: 1.hour.ago)

    visit folder_path(folder)
    assert_no_link article.title
    click_link "Choose feeds"
    fill_in "Find a feed", with: "searchable"
    assert_no_text second.name
    check "folder_feed_#{feed.id}"
    fill_in "Find a feed", with: "Second"
    assert_no_field "folder_feed_#{feed.id}"
    click_button "Update Folder"

    assert_link article.title, href: article_path(article)
    assert_text "1 recent unread"
    assert_selector "time"
    assert_equal [ feed.id ], folder.reload.feed_ids

    click_link "Edit"
    assert_checked_field "folder_feed_#{feed.id}"
    uncheck "folder_feed_#{feed.id}"
    click_button "Update Folder"

    assert_current_path folder_path(folder)
    assert_text "Folder was successfully updated."
    assert_text "No feeds in this folder"
    assert_no_link article.title
    assert_empty folder.reload.feed_ids
  end

  test "automatically loads the remaining folder articles without scrolling" do
    folder = @user.folders.create!(name: "Reading List")
    feed = feeds(:one)
    folder.feed_folders.create!(feed: feed, user: @user)
    feed.articles.insert_all!(102.times.map do |index|
      {
        user_id: @user.id,
        title: "Folder article #{index}",
        url: "https://example.com/folder/#{index}",
        published_at: (index + 1).minutes.ago
      }
    end)

    visit folder_path(folder)
    assert_link "Folder article 101"
    assert_link "Folder article 51"
    assert_link "Folder article 0"
    assert_no_button "Load more"
    assert_selector "turbo-frame[src][complete]", visible: :all, count: 2
    assert_current_path folder_path(folder)
  end

  test "refreshes a folder and shows a new article" do
    url = "https://www.developing.dev/feed"
    title = "New article from folder refresh"
    folder = @user.folders.create!(name: "Reading List")
    feed = @user.feeds.create!(name: "Developing Dev", url: url)
    folder.feed_folders.create!(feed: feed, user: @user)
    stub_feed(url, title: feed.name, article: title)

    visit folder_path(folder)
    assert_no_link title
    click_button "Refresh"

    assert_link title
    assert_current_path folder_path(folder)
    assert feed.articles.exists?(title: title)
  end

  test "marks the folder's unread articles as read" do
    folder = @user.folders.create!(name: "Reading List")
    feed = feeds(:one)
    folder.feed_folders.create!(feed: feed, user: @user)
    article = articles(:one)
    article.update!(title: "Article inside the folder", published_at: 1.hour.ago)
    other_feed = @user.feeds.create!(name: "Outside the folder", url: "https://example.com/feed")
    other_article = other_feed.articles.create!(
      user: @user,
      title: "Article outside the folder",
      url: "https://example.com/unread",
      status: "unread",
      published_at: 1.hour.ago
    )

    visit folder_path(folder)
    assert_link article.title, href: article_path(article)
    assert_no_link other_article.title
    click_button "Mark All Read"

    assert_no_link article.title
    assert_current_path folder_path(folder)
    assert_text "You’re caught up in this folder"
    assert_equal "read", article.reload.status
    assert_equal "unread", other_article.reload.status
  end

  test "renames a folder" do
    folder = @user.folders.create!(name: "Reading List")

    visit folder_path(folder)
    click_link "Edit"
    fill_in "Name", with: "Weekend Reading"
    click_button "Update Folder"

    assert_current_path folder_path(folder)
    assert_selector "h1", text: "Weekend Reading", exact_text: true
    assert_equal "Weekend Reading", folder.reload.name
  end

  test "deletes a folder after confirmation and keeps its feed" do
    folder = @user.folders.create!(name: "Reading List")
    feed = feeds(:one)
    membership = folder.feed_folders.create!(feed: feed, user: @user)

    visit folder_path(folder)
    click_button "Delete"
    within "dialog#turbo-confirm-dialog[open]" do
      assert_text "Sure to delete this folder?"
      click_button "Confirm"
    end

    assert_current_path folders_path
    assert_text "Folder was successfully destroyed."
    assert_no_link folder.name
    assert_not Folder.exists?(folder.id)
    assert_not FeedFolder.exists?(membership.id)
    assert @user.feeds.exists?(feed.id)
  end
end
