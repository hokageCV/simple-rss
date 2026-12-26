require_relative "boot"

ActiveRecord::Base.with_connection do |db|
  abort "Benchmark schema load requires an empty database." if db.tables.any?
end
ActiveRecord::Migration.verbose = false
load Rails.root.join("db/schema.rb")

unless Rails.root.join("app/assets/builds/tailwind.css").file?
  require "rake"
  Rails.application.load_tasks
  Rake::Task["tailwindcss:build"].invoke
end

password = ENV.fetch("BENCHMARK_PASSWORD")
now = Time.current
User.transaction do
  feeds = [ "reader", "other" ].flat_map do |account|
    user = User.create!(name: "Benchmark #{account}", email_address: "#{account}@example.invalid",
      password: password, password_confirmation: password, summarize_articles: false)
    feed_count = account == "reader" ? 20 : 5
    Array.new(feed_count) do |index|
      user.feeds.create!(name: "Synthetic #{account} feed #{index + 1}",
        url: "https://example.invalid/#{account}/feeds/#{index + 1}", is_paused: index >= 18,
        generator: index % 7 == 6 ? "youtube" : "")
    end
  end

  400.times.each_slice(40) do |batches|
    rows = batches.flat_map do |batch|
      feeds.each_with_index.map do |feed, index|
        number = batch * feeds.size + index + 1
        read = number == 2 || batch % 5 == 4
        {
          user_id: feed.user_id,
          feed_id: feed.id,
          title: "Synthetic RSS article ##{number}",
          url: "https://example.invalid/articles/#{number}",
          description: "Synthetic RSS description for article #{number}. " * 4,
          content: "<p>Synthetic article body #{number}.</p>" * 32,
          published_at: now - batch * 80.minutes - index.seconds,
          status: read ? "read" : "unread"
        }
      end
    end
    Article.insert_all!(rows)
  end
end

abort "Expected exactly 10,000 synthetic articles" unless Article.count == 10_000
ActiveRecord::Base.with_connection do |db|
  db.execute("ANALYZE")
  puts "#{db.select_value('SELECT version()')}; Rails #{Rails.version}; Ruby #{RUBY_VERSION}"
end
puts "Active Record pool: #{ActiveRecord::Base.connection_pool.size}"
puts "Seeded #{User.count} users, #{Feed.count} feeds and #{Article.count} articles; GoodJob execution is external."
