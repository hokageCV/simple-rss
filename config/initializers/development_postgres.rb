# Both `rails server` and the Procfile web process enter here.
if Rails.env.development? && defined?(Rails::Server)
  require "pg"

  db = ActiveRecord::Base.connection_db_config
  options = db.configuration_hash
  local = %w[localhost 127.0.0.1].include?(db.host) && (options[:port] || 5432).to_i == 5432
  connection = { host: db.host, port: 5432, user: options[:username], dbname: db.database }

  if local && PG::Connection.ping(connection) != PG::PQPING_OK
    puts "Starting development PostgreSQL..."
    unless system("docker", "compose", "up", "-d", "--wait", "--wait-timeout", "60", "dev-postgres",
                  chdir: Rails.root)
      abort "PostgreSQL failed to start. Check Docker and run `docker compose logs dev-postgres`."
    end
  end
end
