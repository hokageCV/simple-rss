# Simple RSS

Simple-RSS is an RSS aggregator that allows users to subscribe to their favorite RSS feeds, view the latest updates, and read content directly within the app.

![simple-rss-demo][media]

## Features

- Subscribe to and manage multiple RSS feeds
- Read articles directly within the app
- Clean and user-friendly interface for easy navigation
- Export & Import your feeds via OPML
- Save articles to [Raindrop.io](https://raindrop.io)
- AI-powered article summaries (OpenAI, using your own API key)
- Text-to-speech playback for summaries

## Installation

### Prerequisites

- Ruby version specified in [.ruby-version](.ruby-version)
- Docker (or Podman with a Docker-compatible CLI) for the local PostgreSQL databases

### Setup

The whole local environment (containerized PostgreSQL + Rails server + Tailwind watcher) starts with a single command:

```bash
git clone https://github.com/hokageCV/simple-rss.git
cd simple-rss
./bin/setup   # installs deps, starts Postgres, migrates DB, starts the app
```

After the first setup, start the app any time with:

```bash
./bin/dev     # starts Postgres + Rails server + Tailwind watcher
```

Before the first run, copy the environment config and fill in the API keys you have:

```bash
cp .env.example .env
```

Seed the database with sample users (test/dev only; raises in production):

```bash
rails db:seed
```

The seeded users (password: `Test@123`):
- `shoyo@gmail.com` — has 3 feeds in a `newsletters` folder
- `kakashi@gmail.com` — no feeds

Clear all data (test/dev only; raises in production):

```bash
rails db:clean
```

Workflow to reset demo data: `rails db:clean && rails db:seed`

### Running the pieces separately

- PostgreSQL only: `docker compose up -d`
- Rails without the Tailwind watcher: `rails server` (or `bin/rails s`)
- Rails + Tailwind via Procfile: `foreman start -f Procfile.dev`

All development server commands reuse PostgreSQL on `localhost:5432` or start
`dev-postgres` with Docker Compose and wait for it to accept connections.
Stopping Rails leaves PostgreSQL running. Configuring a different host or
port in `DATABASE_URL` skips automatic startup.

## Testing

Run the test suite with a single command (starts the test Postgres container, preps the test database, then runs the tests):

```bash
./bin/test                    # default Rails suite (excludes system tests)
./bin/test test/models/user_test.rb     # single file
./bin/test test/controllers/feeds_controller_test.rb:22  # single test
```

### Browser tests

Run `bundle install`, install Chrome, and start Docker with Compose v2. The runner starts PostgreSQL 16
on localhost port 5433, waits for it to accept connections, and prepares the
test database. Rails starts its own web server. No development server or seed
data is required.

```sh
./bin/test test/system                         # all browser tests
./bin/test test/system/feeds_test.rb           # one feature
./bin/test test/system/folders_test.rb:25      # one example by line number
```

Capybara and Selenium drive headless Chrome. Failure screenshots go to `tmp/screenshots/`.

| System test | Coverage |
| --- | --- |
| `authentication_test.rb` | Sign-up, sign-in, rejected credentials, password reset, sidebar and logout |
| `feeds_test.rb` | Subscribe, edit, validation, fetch latest/all, refresh intervals, share, pause, resume and delete |
| `folders_test.rb` | Create, rename, add/remove feeds, refresh, mark all read and delete |
| `articles_test.rb` | Home filtering, create, edit, read status, scrolling, summaries, speech controls and Raindrop saves |
| `profile_test.rb` | AI settings, summary preferences, OPML import/export, cleanup, refresh and Raindrop connection |

WebMock intercepts outbound Rails requests. The RSS tests parse sample XML
and save real records in the test database. AI and Raindrop responses are
simulated; no API keys or external accounts are needed. OAuth coverage starts
at the callback. Chrome uses a local copy of Tom Select in `test/fixtures/files/`;
keep it in sync with the version in `app/views/layouts/_cdn.html.erb`.

Run browser tests serially because they share HTTP stubs and browser configuration.
Avoid running two `./bin/test` commands concurrently against the same database.

The equivalent manual steps, if you prefer to run them separately:

- Start the test database (PostgreSQL on port 5433)
```bash
  docker compose -f docker-compose.test.yml up --wait
```
- Prepare the test database (RAILS_ENV=test keeps the env check on the test DB, so the dev database isn't required)
```bash
RAILS_ENV=test rails db:test:prepare
```
- Run tests
```bash
rails test
```

The dev and test databases are isolated containers managed by separate compose files: `docker compose up -d` starts only the dev database, and `docker compose -f docker-compose.test.yml up -d` starts only the test database.

## Benchmarking

Run `./bin/benchmark` for a local production-mode baseline of the authenticated home page.
See [benchmark setup and baseline results](docs/benchmark.md).

[media]: https://res.cloudinary.com/dmtacem5p/image/upload/v1739462281/github/simple-rss.gif
