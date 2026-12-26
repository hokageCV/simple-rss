class BenchmarkProfiler
  def initialize(app)
    @app = app
    @totals = Hash.new(0)
    @lock = Mutex.new

    ActiveSupport::Notifications.monotonic_subscribe("sql.active_record") do |_, start, finish, _, payload|
      next if payload[:cached] || payload[:name] == "SCHEMA"

      @lock.synchronize do
        @totals[:queries] += 1
        @totals[:sql_ms] += (finish - start) * 1000
      end
    end
  end

  def call(env)
    # The client samples cumulative counters only between stages, with Puma idle.
    if env["PATH_INFO"] == "/__profile"
      stats = @lock.synchronize { @totals.dup }
      stats[:cpu_ms] = Process.clock_gettime(Process::CLOCK_PROCESS_CPUTIME_ID, :float_millisecond)
      stats[:objects] = GC.stat(:total_allocated_objects)
      stats[:gc_ms] = GC.total_time / 1e6
      stats[:rss_mib] = File.read("/proc/self/status")[/^VmRSS:\s+(\d+)/, 1].to_i / 1024.0
      return [ 200, { "content-type" => "application/json" }, [ stats.to_json ] ]
    end

    start = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    response = @app.call(env)
    elapsed = Process.clock_gettime(Process::CLOCK_MONOTONIC) - start
    @lock.synchronize { @totals[:rack_ms] += elapsed * 1000 }
    response
  end
end
