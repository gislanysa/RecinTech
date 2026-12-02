//// Starting point of the application and supervision tree.

import envoy
import filepath
import gleam/erlang/process
import gleam/otp/actor
import gleam/otp/static_supervisor as supervisor
import gleam/result
import mist
import pog
import server/admin
import server/email
import server/web
import wisp.{type Request, type Response}
import wisp/wisp_mist

/// Start the application.
pub fn main() -> Nil {
  wisp.configure_logger()

  //   Postgres
  let db_process_name = process.new_name("db_connection_pool")
  let assert Ok(database_url) = envoy.get("DATABASE_URL")
  let assert Ok(pog_config) = pog.url_config(db_process_name, database_url)
  let database = pog.named_connection(db_process_name)

  // others
  let assert Ok(static_directory) = static_directory()
  let assert Ok(secret_key) = envoy.get("SECRET_KEY")
  let context = web.Context(database:, static_directory:)
  let handler = web.handle_request(_, context)

  // start supervision tree
  let assert Ok(_) = start_supervision_tree(handler, pog_config, secret_key)

  // register a default admin only when credentials are provided via env
  case envoy.get("ADMIN_EMAIL"), envoy.get("ADMIN_PASSWORD") {
    Ok(raw_email), Ok(password) if password != "" ->
      case email.parse(raw_email) {
        Ok(parsed_email) -> {
          let assert Ok(_) =
            admin.seed(context.database, parsed_email, password)
          Nil
        }
        Error(_) -> Nil
      }
    _, _ -> Nil
  }
  process.sleep_forever()
}

/// Provides access to the `static` directory inside the application's
/// private directory. Useful for storing static assets like CSS files.
pub fn static_directory() -> Result(String, Nil) {
  use priv_directory <- result.map(wisp.priv_directory("server"))
  filepath.join(priv_directory, "static")
}

/// Starts the application's supervision tree, including the HTTP server and
/// the Postgres connection pool.
pub fn start_supervision_tree(
  handler: fn(Request) -> Response,
  database_config: pog.Config,
  secret_key: String,
) -> Result(actor.Started(supervisor.Supervisor), actor.StartError) {
  // HTTP requests handler
  let http_server =
    wisp_mist.handler(handler, secret_key)
    |> mist.new
    |> mist.bind("0.0.0.0")
    |> mist.port(8000)

  // Adding everything to the supervision tree
  supervisor.new(supervisor.OneForOne)
  |> supervisor.add(mist.supervised(http_server))
  |> supervisor.add(pog.supervised(database_config))
  |> supervisor.start
}
