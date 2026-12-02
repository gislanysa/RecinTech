//// Users with elevated permissions

import argus
import gleam/dynamic/decode
import gleam/int
import gleam/json
import gleam/list
import gleam/option.{type Option}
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

fn pg_uuid_decoder() -> decode.Decoder(uuid.Uuid) {
  use bit_array <- decode.then(decode.bit_array)
  case uuid.from_bit_array(bit_array) {
    Ok(id) -> decode.success(id)
    Error(_) -> decode.failure(uuid.v7(), "Uuid")
  }
}

/// List all administrators ordered by creation date descending.
pub fn list_all(database: pog.Connection) -> Result(List(Admin), AdminError) {
  let decoder = {
    use id <- decode.field(0, pg_uuid_decoder())
    use name <- decode.field(1, decode.string)
    use email_raw <- decode.field(2, decode.string)
    use assigned_role <- decode.field(3, decode.string)
    use is_active <- decode.field(4, decode.bool)
    use created_at <- decode.field(5, pog.timestamp_decoder())
    use updated_at <- decode.field(6, pog.timestamp_decoder())
    decode.success(#(
      id,
      name,
      email_raw,
      assigned_role,
      is_active,
      created_at,
      updated_at,
    ))
  }

  let sql_query =
    "SELECT id, name, email, assigned_role, is_active, created_at, updated_at
     FROM public.admin_user
     ORDER BY created_at DESC;"

  use returned <- result.try(
    pog.query(sql_query)
    |> pog.returning(decoder)
    |> pog.execute(database)
    |> result.map_error(DatabaseError),
  )

  list.try_map(returned.rows, fn(row) {
    let #(id, name, email_raw, role, is_active, created_at, updated_at) = row
    use parsed_email <- result.map(
      email.parse(email_raw)
      |> result.replace_error(InvalidEmail(email_raw)),
    )
    Admin(
      id:,
      name:,
      email: parsed_email,
      role:,
      is_active:,
      created_at:,
      updated_at:,
    )
  })
}

/// Update an administrator's name, role, or active status.
pub fn update(
  database: pog.Connection,
  id: uuid.Uuid,
  name: Option(String),
  assigned_role: Option(String),
  is_active: Option(Bool),
) -> Result(Admin, AdminError) {
  let decoder = {
    use row_id <- decode.field(0, pg_uuid_decoder())
    use row_name <- decode.field(1, decode.string)
    use email_raw <- decode.field(2, decode.string)
    use row_role <- decode.field(3, decode.string)
    use row_active <- decode.field(4, decode.bool)
    use created_at <- decode.field(5, pog.timestamp_decoder())
    use updated_at <- decode.field(6, pog.timestamp_decoder())
    decode.success(#(
      row_id,
      row_name,
      email_raw,
      row_role,
      row_active,
      created_at,
      updated_at,
    ))
  }

  let sql_query =
    "UPDATE public.admin_user
     SET
       name = COALESCE($2, name),
       assigned_role = COALESCE($3, assigned_role),
       is_active = COALESCE($4, is_active),
       updated_at = CURRENT_TIMESTAMP
     WHERE id = $1::uuid
     RETURNING id, name, email, assigned_role, is_active, created_at, updated_at;"

  use returned <- result.try(
    pog.query(sql_query)
    |> pog.parameter(pog.text(uuid.to_string(id)))
    |> pog.parameter(pog.nullable(pog.text, name))
    |> pog.parameter(pog.nullable(pog.text, assigned_role))
    |> pog.parameter(pog.nullable(pog.bool, is_active))
    |> pog.returning(decoder)
    |> pog.execute(database)
    |> result.map_error(DatabaseError),
  )

  use row <- result.try(
    list.first(returned.rows)
    |> result.replace_error(NotFound(id)),
  )

  let #(row_id, row_name, email_raw, role, row_active, created_at, updated_at) =
    row
  use parsed_email <- result.map(
    email.parse(email_raw)
    |> result.replace_error(InvalidEmail(email_raw)),
  )
  Admin(
    id: row_id,
    name: row_name,
    email: parsed_email,
    role:,
    is_active: row_active,
    created_at:,
    updated_at:,
  )
}

/// Update `is_active` and/or `is_featured` on a Startup.
pub fn set_startup_flags(
  database: pog.Connection,
  id: uuid.Uuid,
  is_active: Option(Bool),
  is_featured: Option(Bool),
) -> Result(Nil, AdminError) {
  let sql_query =
    "UPDATE public.startup
     SET
       is_active = COALESCE($2, is_active),
       is_featured = COALESCE($3, is_featured),
       updated_at = CURRENT_TIMESTAMP
     WHERE id = $1::uuid;"

  pog.query(sql_query)
  |> pog.parameter(pog.text(uuid.to_string(id)))
  |> pog.parameter(pog.nullable(pog.bool, is_active))
  |> pog.parameter(pog.nullable(pog.bool, is_featured))
  |> pog.execute(database)
  |> result.map_error(DatabaseError)
  |> result.replace(Nil)
}

/// Update `is_active` on a Company.
pub fn set_company_active(
  database: pog.Connection,
  id: uuid.Uuid,
  is_active: Bool,
) -> Result(Nil, AdminError) {
  let sql_query =
    "UPDATE public.company
     SET is_active = $2, updated_at = CURRENT_TIMESTAMP
     WHERE id = $1::uuid;"

  pog.query(sql_query)
  |> pog.parameter(pog.text(uuid.to_string(id)))
  |> pog.parameter(pog.bool(is_active))
  |> pog.execute(database)
  |> result.map_error(DatabaseError)
  |> result.replace(Nil)
}

/// List registered companies as JSON array for Admin & discovery.
pub fn list_companies_json(
  database: pog.Connection,
  limit: Int,
  offset: Int,
) -> Result(json.Json, AdminError) {
  let decoder = {
    use id <- decode.field(0, pg_uuid_decoder())
    use name <- decode.field(1, decode.string)
    use size <- decode.field(2, decode.string)
    use email_raw <- decode.field(3, decode.string)
    use cnpj <- decode.field(4, decode.string)
    use city <- decode.field(5, decode.string)
    use state <- decode.field(6, decode.string)
    use website <- decode.field(7, decode.string)
    use is_active <- decode.field(8, decode.bool)
    use created_at <- decode.field(9, pog.timestamp_decoder())
    decode.success(
      json.object([
        #("id", internal.uuid_to_json(id)),
        #("name", json.string(name)),
        #("size", json.string(size)),
        #("email", json.string(email_raw)),
        #("cnpj", json.string(cnpj)),
        #("city", json.string(city)),
        #("state", json.string(state)),
        #("website", json.string(website)),
        #("is_active", json.bool(is_active)),
        #("created_at", internal.timestamp_to_json(created_at)),
      ]),
    )
  }

  let sql_query =
    "SELECT id, name, size::text, email, cnpj, city, state, website, is_active, created_at
     FROM public.company
     ORDER BY created_at DESC
     LIMIT $1 OFFSET $2;"

  use returned <- result.map(
    pog.query(sql_query)
    |> pog.parameter(pog.int(limit))
    |> pog.parameter(pog.int(offset))
    |> pog.returning(decoder)
    |> pog.execute(database)
    |> result.map_error(DatabaseError),
  )

  json.array(returned.rows, fn(x) { x })
}

/// Compute global platform KPIs for the Admin dashboard.
pub fn get_metrics_json(
  database: pog.Connection,
) -> Result(json.Json, AdminError) {
  let decoder = {
    use total_startups <- decode.field(0, decode.int)
    use startups_ativas <- decode.field(1, decode.int)
    use startups_destaque <- decode.field(2, decode.int)
    use total_empresas <- decode.field(3, decode.int)
    use empresas_ativas <- decode.field(4, decode.int)
    use total_demandas <- decode.field(5, decode.int)
    use demandas_abertas <- decode.field(6, decode.int)
    use volume_financeiro <- decode.field(7, decode.float)
    use total_admins <- decode.field(8, decode.int)
    use total_aplicacoes <- decode.field(9, decode.int)
    use aplicacoes_aceitas <- decode.field(10, decode.int)
    use pacotes_desbloqueio <- decode.field(11, decode.int)

    let taxa_conversao = case total_aplicacoes > 0 {
      True -> int.min(100, { aplicacoes_aceitas * 100 } / total_aplicacoes)
      False -> 0
    }

    decode.success(
      json.object([
        #("totalStartups", json.int(total_startups)),
        #("startupsAtivas", json.int(startups_ativas)),
        #("startupsDestaque", json.int(startups_destaque)),
        #("totalEmpresas", json.int(total_empresas)),
        #("empresasAtivas", json.int(empresas_ativas)),
        #("totalDemandas", json.int(total_demandas)),
        #("demandasAbertas", json.int(demandas_abertas)),
        #("volumeFinanceiroTotal", json.float(volume_financeiro)),
        #("totalAdmins", json.int(total_admins)),
        #("taxaConversaoMatches", json.int(taxa_conversao)),
        #("pacotesDestaqueContratados", json.int(startups_destaque)),
        #("pacotesDesbloqueioContratados", json.int(pacotes_desbloqueio)),
      ]),
    )
  }

  let sql_query =
    "SELECT
       (SELECT COUNT(*)::int FROM public.startup),
       (SELECT COUNT(*)::int FROM public.startup WHERE is_active = TRUE),
       (SELECT COUNT(*)::int FROM public.startup WHERE is_featured = TRUE),
       (SELECT COUNT(*)::int FROM public.company),
       (SELECT COUNT(*)::int FROM public.company WHERE is_active = TRUE),
       (SELECT COUNT(*)::int FROM public.demand),
       (SELECT COUNT(*)::int FROM public.demand WHERE demand_status = 'open_demand'),
       (SELECT COALESCE(SUM(budget), 0)::float8 FROM public.demand),
       (SELECT COUNT(*)::int FROM public.admin_user),
       (SELECT COUNT(*)::int FROM public.demand_application),
       (SELECT COUNT(*)::int FROM public.demand_application WHERE application_status = 'accepted_application'),
       (SELECT COUNT(*)::int FROM public.demand WHERE unlocked_full_list = TRUE);"

  use returned <- result.try(
    pog.query(sql_query)
    |> pog.returning(decoder)
    |> pog.execute(database)
    |> result.map_error(DatabaseError),
  )

  case list.first(returned.rows) {
    Ok(metrics) -> Ok(metrics)
    Error(_) -> Ok(json.object([]))
  }
}

/// Record an audit event in `public.audit_log`.
pub fn record_audit(
  database: pog.Connection,
  actor_type: String,
  actor_id: Option(uuid.Uuid),
  action: String,
  resource_type: String,
  resource_id: Option(uuid.Uuid),
  metadata: String,
) -> Nil {
  let sql_query =
    "INSERT INTO public.audit_log (actor_type, actor_id, action, resource_type, resource_id, metadata)
     VALUES ($1, $2::uuid, $3, $4, $5::uuid, $6);"

  let _ =
    pog.query(sql_query)
    |> pog.parameter(pog.text(actor_type))
    |> pog.parameter(pog.nullable(
      pog.text,
      option.map(actor_id, uuid.to_string),
    ))
    |> pog.parameter(pog.text(action))
    |> pog.parameter(pog.text(resource_type))
    |> pog.parameter(pog.nullable(
      pog.text,
      option.map(resource_id, uuid.to_string),
    ))
    |> pog.parameter(pog.text(metadata))
    |> pog.execute(database)

  Nil
}

/// List recent audit log entries as JSON array.
pub fn list_audit_json(
  database: pog.Connection,
  limit: Int,
) -> Result(json.Json, AdminError) {
  let decoder = {
    use id <- decode.field(0, pg_uuid_decoder())
    use actor_type <- decode.field(1, decode.string)
    use actor_id <- decode.field(2, decode.optional(pg_uuid_decoder()))
    use action <- decode.field(3, decode.string)
    use resource_type <- decode.field(4, decode.string)
    use resource_id <- decode.field(5, decode.optional(pg_uuid_decoder()))
    use metadata <- decode.field(6, decode.string)
    use occurred_at <- decode.field(7, pog.timestamp_decoder())

    decode.success(
      json.object([
        #("id", internal.uuid_to_json(id)),
        #("actor_type", json.string(actor_type)),
        #("actor_id", json.nullable(actor_id, internal.uuid_to_json)),
        #("action", json.string(action)),
        #("resource_type", json.string(resource_type)),
        #("resource_id", json.nullable(resource_id, internal.uuid_to_json)),
        #("metadata", json.string(metadata)),
        #("occurred_at", internal.timestamp_to_json(occurred_at)),
      ]),
    )
  }

  let sql_query =
    "SELECT id, actor_type, actor_id, action, resource_type, resource_id, metadata, occurred_at
     FROM public.audit_log
     ORDER BY occurred_at DESC
     LIMIT $1;"

  use returned <- result.map(
    pog.query(sql_query)
    |> pog.parameter(pog.int(limit))
    |> pog.returning(decoder)
    |> pog.execute(database)
    |> result.map_error(DatabaseError),
  )

  json.array(returned.rows, fn(x) { x })
}

/// Delete a Startup account (cascades to canvas, tags, applications, connections, consents).
pub fn delete_startup_account(
  database: pog.Connection,
  id: uuid.Uuid,
) -> Result(Nil, AdminError) {
  let sql_query = "DELETE FROM public.startup WHERE id = $1::uuid RETURNING id;"
  let decoder = {
    use deleted_id <- decode.field(0, pg_uuid_decoder())
    decode.success(deleted_id)
  }
  use returned <- result.try(
    pog.query(sql_query)
    |> pog.parameter(pog.text(uuid.to_string(id)))
    |> pog.returning(decoder)
    |> pog.execute(database)
    |> result.map_error(DatabaseError),
  )
  case list.first(returned.rows) {
    Ok(_) -> Ok(Nil)
    Error(_) -> Error(NotFound(id))
  }
}

/// Delete a Company account (cascades to demands, applications, connections, consents).
pub fn delete_company_account(
  database: pog.Connection,
  id: uuid.Uuid,
) -> Result(Nil, AdminError) {
  let sql_query = "DELETE FROM public.company WHERE id = $1::uuid RETURNING id;"
  let decoder = {
    use deleted_id <- decode.field(0, pg_uuid_decoder())
    decode.success(deleted_id)
  }
  use returned <- result.try(
    pog.query(sql_query)
    |> pog.parameter(pog.text(uuid.to_string(id)))
    |> pog.returning(decoder)
    |> pog.execute(database)
    |> result.map_error(DatabaseError),
  )
  case list.first(returned.rows) {
    Ok(_) -> Ok(Nil)
    Error(_) -> Error(NotFound(id))
  }
}
