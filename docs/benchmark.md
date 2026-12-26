# Local home page benchmark

## Database choice

`config/database.yml` points tests at `simple_rss_test` on `localhost:5433`.
`docker-compose.test.yml` runs PostgreSQL 16 with a persistent named volume, and
`bin/test` prepares the test schema before Minitest loads its fixtures. This is
appropriate for integration tests, but benchmark rows could interfere with fixtures,
and test preparation could change the benchmark data between runs. Rails test mode
also differs from the production configuration this benchmark is intended to measure.

## Run it

Install the bundle using the Ruby version in `.ruby-version`. The runner needs Bash,
Python 3.8+ and a local Docker daemon with access to `postgres:16`.

```bash
./bin/benchmark                                           # full baseline
./bin/benchmark --seconds 2 --warmup 1 --concurrency 1 4   # smoke test
./bin/benchmark --help
```

Each run boots a fresh PostgreSQL 16 container with a temporary filesystem, a random
database name and password, and an ephemeral loopback port. The Rails bootstrap
requires a loopback benchmark URL in production mode, and the seed script requires
an empty database before loading `db/schema.rb`. The runner skips local `.env` files
and Rails credentials, supplies dummy OAuth configuration, and uses synthetic users,
feeds and articles. It disables in-process GoodJob execution and cron and checks that
no jobs were queued. It builds the usual ignored Tailwind CSS file if it is missing.
The runner shuts down Puma and removes the container and temporary logs/cache on exit.

## Workload

* Two synthetic users, 25 feeds and 10,000 articles. The measured user owns 8,000
  articles in 20 feeds, including paused feeds, read articles and articles older
  than the home page's time window. The seed runs PostgreSQL `ANALYZE` before load.
* The client verifies the anonymous redirect, signs in through the normal form
  with CSRF protection, then checks that authenticated `GET /` renders 50 seeded
  items and a pagination cursor. Preflight also checks that recent read,
  paused-feed and other-user articles are excluded. Each timed response is checked
  for HTTP 200, HTML, the seeded page marker, 50 article IDs and a next cursor.
* The Python standard-library client runs one outstanding request per client,
  reusing HTTP connections and one synthetic session. It uses loopback HTTP under
  Rails production's existing `assume_ssl` setting and sends the secure session
  cookie explicitly. The default run warms up for 5 seconds at concurrency 1 and
  measures 15 seconds each at 1, 2, 4, 8, 16 and 32 concurrent clients.
* Each stage stops starting requests at its deadline and waits for in-flight
  requests. Valid requests per second use that full elapsed time. Latencies are
  client-side through receipt of the full response body, and percentiles use only
  valid responses. Transport errors, timeouts, unexpected statuses and invalid
  pages count as errors; the runner reports errors by type and exits nonzero.

## Baseline: 2026-12-26

App revision `df35146`; Linux 6.19.14 (Fedora), AMD Ryzen 7 7735HS, 16 logical CPUs,
12 GiB RAM. Ruby 4.0.1, Rails 8.1.4.1, Puma 8.2.0 (single process, 3 threads,
Active Record pool of 5), PostgreSQL 16.11, Python 3.14.4. The validated page was
118,024 bytes. The warmup served 151 valid responses with zero errors.

| Clients | Elapsed (s) | Requests | Errors | Valid req/s | p50 (ms) | p95 (ms) | p99 (ms) | Max (ms) |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 15.01 | 550 | 0 | 36.63 | 24.2 | 37.9 | 42.8 | 64.1 |
| 2 | 15.04 | 704 | 0 | 46.82 | 39.9 | 60.3 | 65.3 | 94.2 |
| 4 | 15.03 | 747 | 0 | 49.69 | 73.9 | 121.7 | 133.4 | 159.3 |
| 8 | 15.15 | 710 | 0 | 46.86 | 175.2 | 215.0 | 242.4 | 279.7 |
| 16 | 15.31 | 709 | 0 | 46.31 | 337.1 | 429.7 | 472.0 | 490.7 |
| 32 | 15.71 | 671 | 0 | 42.70 | 746.4 | 826.7 | 843.8 | 852.0 |

All 4,091 measured requests passed. Throughput peaked at four clients in this
run. At higher concurrency, throughput fell while p95 latency continued to rise.
This is consistent with requests queueing under load; the run did not profile
where that time was spent.

This is one short, warm, closed-loop run against the same first page and user.
Client, Rails and PostgreSQL shared one machine and the database used temporary
storage. The run does not cover browser assets or Turbo pagination requests,
production TLS/proxies, feed refresh, writes, background jobs or external APIs.
The numbers provide a local comparison point rather than a production capacity
estimate.

## Profiling the plateau

Run `BENCHMARK_PROFILE=1 ./bin/benchmark` on Linux with the default single Puma
process. Only the benchmark Rack stack exposes `/__profile`. The client samples
process counters before and after each stage. The default workload produced
4,397 valid responses and zero errors in this separate run.

| Clients | Req/s | p95 ms | Mean client ms | Mean Rack ms | SQL ms | CPU ms | GC ms | CPU % | RSS MiB |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 39.99 | 36.0 | 23.92 | 23.19 | 7.21 | 16.83 | 2.67 | 67.3 | 208.6 |
| 2 | 48.63 | 55.2 | 39.96 | 36.48 | 15.04 | 17.47 | 2.59 | 84.9 | 215.7 |
| 4 | 51.80 | 116.0 | 75.96 | 55.86 | 22.69 | 17.59 | 2.53 | 91.1 | 217.9 |
| 8 | 52.10 | 179.1 | 151.80 | 56.25 | 22.90 | 17.39 | 2.51 | 90.6 | 222.5 |
| 16 | 51.39 | 351.5 | 307.48 | 57.34 | 22.79 | 17.56 | 2.61 | 90.2 | 225.2 |
| 32 | 45.40 | 764.5 | 689.11 | 64.75 | 25.39 | 20.32 | 5.16 | 92.3 | 235.5 |

SQL, process CPU, allocated objects and GC time are stage totals divided by
requests. They overlap and cannot be added. CPU 100% means one logical CPU.
RSS is end-of-stage resident memory. Counter deltas include sampling overhead.
Active Record reported three uncached, non-schema SQL events per request at
every stage. SQL wall time includes client-side waits and scheduling. Each
request allocated about 21,915 Ruby objects. GC time doubled at 32 clients;
the short run cannot establish a memory leak.

At eight clients, 52.10 req/s × 0.05625 s inside Rack implies 2.93 of three
threads busy on average. At 32, the mean 624 ms outside Rack includes queueing,
HTTP handling and response transfer. This strongly suggests queueing, though
the profiler does not measure Puma queue depth directly. Compare two workers
at three threads each next, tracking memory and database load separately.
