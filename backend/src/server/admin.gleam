//// Users with elevated permissions

import argus
import gleam/dynamic/decode
import gleam/json
import gleam/list
import gleam/result
import gleam/time/timestamp
import pog
import server/admin/sql
import server/email
import server/internal
import youid/uuid

pub type AdminError {
  /// Failed to query the Database
  DatabaseError(pog.QueryError)
  /// Admin email has invalid format
  InvalidEmail(String)
  /// Failed to hash the Admin's password
  HashError(argus.HashError)
  /// Something went wrong when registering an Admin
  FailedToRegisterAdmin
  /// Email doesn't belong to a registered Admin
  EmailNotFound(email: email.Email)
  /// Admin provided an incorrect password during login
  WrongPassword
  /// Admin was not found in the Database
  NotFound(uuid.Uuid)
  /// Email is already registered
  EmailConflict(value: email.Email)

  /// Admin's account is not currently active
  DeactivatedAccount(uuid.Uuid)
}

pub type Admin {
  Admin(
    id: uuid.Uuid,
    name: String,
    email: email.Email,
    role: String,
    is_active: Bool,
    created_at: timestamp.Timestamp,
    updated_at: timestamp.Timestamp,
  )
}

/// A decoder that decodes `Admin` values
pub fn decoder() -> decode.Decoder(Admin) {
  use id <- decode.field("id", internal.uuid_decoder())
  use name <- decode.field("name", decode.string)
  use email <- decode.field("email", email.decoder())
  use role <- decode.field("role", decode.string)
  use is_active <- decode.field("is_active", decode.bool)
  use created_at <- decode.field("created_at", internal.timestamp_decoder())
  use updated_at <- decode.field("updated_at", internal.timestamp_decoder())

  decode.success(Admin(
    id:,
    name:,
    email:,
    role:,
    is_active:,
    created_at:,
    updated_at:,
  ))
}

/// Encode an `Admin` into JSON
pub fn to_json(admin: Admin) -> json.Json {
  let Admin(id:, name:, email:, role:, is_active:, created_at:, updated_at:) =
    admin

  json.object([
    #("id", internal.uuid_to_json(id)),
    #("name", json.string(name)),
    #("email", email.to_json(email)),
    #("role", json.string(role)),
    #("is_active", json.bool(is_active)),
    #("created_at", internal.timestamp_to_json(created_at)),
    #("updated_at", internal.timestamp_to_json(updated_at)),
  ])
}

/// Register an Admin in the Database.
///
/// The password is hashed before being stored, and email must be unique.
///
/// ## Examples
///
/// ```gleam
/// let result = admin.register(
///   context.database,
///   name: "Critic Level",
///   email: email,
///   password: "wibble",
///   assigned_role: "Developer",
/// )
///
/// case result {
///   Ok(admin) -> wisp.response(201)
///   Error(admin.EmailConflict(..)) -> wisp.response(409)
///   Error(_) -> wisp.internal_server_error()
/// }
/// ```
pub fn register(
  database: pog.Connection,
  name name: String,
  email email: email.Email,
  password password: String,
  assigned_role role: String,
) -> Result(Admin, AdminError) {
  use hash <- result.try(
    argus.hasher()
    |> argus.hash(password)
    |> result.map_error(HashError)
    |> result.map(fn(output) { output.encoded_hash }),
  )

  let result = sql.register(database, name, email.to_string(email), hash, role)

  use returned <- result.try(case result {
    // Every Admin Email needs to be unique.
    Error(pog.ConstraintViolated(constraint: "admin_user_email_key", ..)) ->
      Error(EmailConflict(value: email))

    Ok(data) -> Ok(data)
    Error(error) -> Error(DatabaseError(error))
  })

  use row <- result.try(
    list.first(returned.rows)
    |> result.replace_error(FailedToRegisterAdmin),
  )

  use email <- result.map(
    email.parse(row.email)
    |> result.replace_error(InvalidEmail(row.email)),
  )

  Admin(
    id: row.id,
    name: row.name,
    email: email,
    role: row.assigned_role,
    is_active: row.is_active,
    created_at: row.created_at,
    updated_at: row.updated_at,
  )
}

/// Verifies the provided `email` and `password`, checking if they match the
/// ones stored in our Database. Returns the Admin's information if correct.
///
/// ## Examples
///
/// ```gleam
/// let result = admin.verify(
///   context.database,
///   email: "admin@recintech.dev",
///   password: "password",
/// )
///
/// case result {
///   Error(admin.EmailNotFound(..))
///   | Error(admin.WrongPassword) -> wisp.response(401)
///   Ok(admin) -> wisp.ok()
///   Error(admin.NotFound(_)) -> wisp.not_found()
///   Error(_) -> wisp.internal_server_error()
/// }
/// ```
pub fn verify(
  database: pog.Connection,
  email email: email.Email,
  password password: String,
) -> Result(Admin, AdminError) {
  use returned <- result.try(
    sql.get_credentials(database, email.to_string(email))
    |> result.map_error(DatabaseError),
  )

  use row <- result.try(
    list.first(returned.rows)
    |> result.replace_error(EmailNotFound(email:)),
  )

  // Check if the Admin account is currently active
  use _ <- result.try(case row.is_active {
    True -> Ok(Nil)
    False -> Error(DeactivatedAccount(row.id))
  })

  // Comparing the given password with the value stored in our Database
  case argus.verify(row.password_hash, password) {
    // Correct password, we can query the user information
    // and send it to the client.
    Ok(True) -> get(database, row.id)

    // Incorrect password
    Ok(False) -> Error(WrongPassword)

    // Something went wrong when hashing the user password
    Error(error) -> Error(HashError(error))
  }
}

/// Fetch an Admin from the Database by ID.
///
/// ## Examples
///
/// ```gleam
/// case admin.get(context.database, id) {
///   Ok(admin) -> wisp.ok()
///   Error(admin.NotFound(_)) -> wisp.not_found()
///   Error(_) -> wisp.internal_server_error()
/// }
/// ```
pub fn get(
  database: pog.Connection,
  id: uuid.Uuid,
) -> Result(Admin, AdminError) {
  use returned <- result.try(
    sql.get(database, id)
    |> result.map_error(DatabaseError),
  )

  use row <- result.try(
    list.first(returned.rows)
    |> result.replace_error(NotFound(id)),
  )

  use email <- result.map(
    email.parse(row.email)
    |> result.replace_error(InvalidEmail(row.email)),
  )

  Admin(
    id: row.id,
    name: row.name,
    email: email,
    role: row.assigned_role,
    is_active: row.is_active,
    created_at: row.created_at,
    updated_at: row.updated_at,
  )
}

/// Check if there is already an admin registered in the Database, and register
/// a new one if none is found.
///
/// Run this function when starting the server.
pub fn seed(
  database: pog.Connection,
  email: email.Email,
  password: String,
) -> Result(Nil, AdminError) {
  use returned <- result.try(
    sql.check_empty(database)
    |> result.map_error(DatabaseError),
  )

  case returned.rows {
    // No administrators found
    [] ->
      register(
        database,
        name: "Admin",
        email:,
        password:,
        assigned_role: "Default",
      )
      |> result.replace(Nil)

    // There is already an admin registered
    [_found, ..] -> Ok(Nil)
  }
}
