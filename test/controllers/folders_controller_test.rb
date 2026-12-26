require "test_helper"

class FoldersControllerTest < ActionDispatch::IntegrationTest
  setup do
    @user = users(:one)
    @folder = @user.folders.create!(name: "Reading List")
    @folder.feed_folders.create!(feed: feeds(:one), user: @user)
    sign_in_as(@user)
  end

  test "rejects foreign feed selections without changing the folder or memberships" do
    patch folder_url(@folder), params: { folder: { name: "Renamed", feed_ids: [ feeds(:two).id ] } }

    assert_response :unprocessable_entity
    assert_select "[role='alert']", text: /Choose only feeds/
    assert_equal "Reading List", @folder.reload.name
    assert_equal [ feeds(:one).id ], @folder.feed_ids

    assert_no_difference -> { @user.folders.count } do
      post folders_url, params: { folder: { name: "Other feed", feed_ids: [ feeds(:two).id ] } }
    end
    assert_response :unprocessable_entity
  end

  test "shows counts and activity only for owned feeds and articles" do
    feed = feeds(:one)
    feed.update!(last_refreshed_at: 1.day.ago)
    articles(:one).update!(published_at: 1.hour.ago)
    articles(:two).update!(feed: feed, published_at: 1.hour.ago)
    feeds(:two).update!(last_refreshed_at: Time.current)
    @folder.feed_folders.create!(feed: feeds(:two), user: @user)

    get folders_url
    assert_response :success
    assert_select "#folder_#{@folder.id}", text: /1 feed\s+1 recent unread/
    assert_select "#folder_#{@folder.id} time[datetime='#{feed.last_refreshed_at.iso8601}']"

    get folder_url(@folder)
    assert_response :success
    assert_select "#article_#{articles(:two).id}", count: 0
    assert_select "#article_#{articles(:one).id}"
  end
end
