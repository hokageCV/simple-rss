require_relative "../../config/boot"
require "rails"
require "dotenv"

benchmark_url = %r{\Apostgresql://benchmark:[0-9a-f]{32}@127\.0\.0\.1:\d+/simple_rss_benchmark_[0-9a-f]{32}\z}
unless Rails.env.production? && benchmark_url.match?(ENV.fetch("DATABASE_URL", ""))
  abort "Use bin/benchmark to boot Rails against a disposable benchmark database."
end

run_dir = ENV.fetch("BENCHMARK_RUN_DIR")
# Rails loads Dotenv when defining the application; an empty list falls back to .env.
Dotenv::Rails.files = [File.join(run_dir, ".env")]
require_relative "../../config/application"

Rails.application.config.paths["log"] = [File.join(run_dir, "rails.log")]
Rails.application.config.credentials.content_path = File.join(run_dir, "credentials.yml.enc")
Rails.application.config.credentials.key_path = File.join(run_dir, "master.key")
Rails.application.config.before_initialize do |app|
  # GoodJob's application config takes precedence over GOOD_JOB_EXECUTION_MODE.
  app.config.good_job.execution_mode = :external
  app.config.good_job.enable_cron = false
end

require_relative "../../config/environment"
abort "Unexpected GoodJob execution mode" unless GoodJob.configuration.execution_mode == :external
