require_relative "boot"

if ENV["BENCHMARK_PROFILE"] == "1"
  require_relative "profiler"
  use BenchmarkProfiler
end

run Rails.application
Rails.application.load_server
