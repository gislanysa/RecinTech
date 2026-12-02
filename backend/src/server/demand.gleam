//// Demands represent problems or needs posted by companies
//// seeking solutions from startups.

import gleam/bool
import gleam/dynamic/decode
import gleam/json
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/result
import gleam/time/timestamp
import pog
import server/demand/sql
import server/expertise
import server/internal
import server/segment
import server/service
import server/technology
import youid/uuid

pub const max_budget = 9_999_999_999.99

pub type DemandError {
  /// Failed to query the Database
  DatabaseError(pog.QueryError)
  /// Demand was not found in the Database
  NotFound(uuid.Uuid)
  /// Tried to created a Demand for a Company that is not registered
  CompanyNotFound(uuid.Uuid)
  /// Something went wrong when registering a new Demand
  FailedToRegisterDemand
  /// Budget cannot be a negative value
  InvalidBudget

  // Assignment errors --------------------------------------------------------
  //
  /// Segment, technology, etc is already assigned
  AssignmentConflict(uuid.Uuid)
  /// Tried to assign an entity that is not registered
  AssignedMissingEntity(uuid.Uuid)
  /// Failed to assign entity to a demand for unknown reasons
  AssignmentFailure(uuid.Uuid)
  /// Failed to unassign entity from a demand for unknown reasons
  AssignmentNotFound(uuid.Uuid)
  /// No application found from the given startup
  ApplicationNotFound(demand: uuid.Uuid, startup: uuid.Uuid)
}

/// The lifecycle state of a Company's [Demand](#Demand).
pub type Status {
  /// The Company is accepting matches or proposals for this demand.
  Open
  /// The Company has finished the demand, either because it was fulfilled
  /// or because it is no longer accepting proposals.
  Closed
  /// The Company withdrew the demand before it was fulfilled.
  Canceled
}

/// The state of a Startup's [Application](#Application) to a [Demand](#Demand).
pub type ApplicationStatus {
  /// The Startup is waiting for the Company's decision.
  Pending
  /// The Company accepted the application.
  Accepted
  /// The Company declined the application.
  Declined
}

/// Encode an `ApplicationStatus` into JSON
fn application_status_to_json(
  application_status: ApplicationStatus,
) -> json.Json {
  case application_status {
    Pending -> json.string("pending")
    Accepted -> json.string("accepted")
    Declined -> json.string("declined")
  }
}

/// A decoder that decodes `ApplicationStatus` values.
fn application_status_decoder() -> decode.Decoder(ApplicationStatus) {
  use variant <- decode.then(decode.string)
  case variant {
    "pending" -> decode.success(Pending)
    "accepted" -> decode.success(Accepted)
    "declined" -> decode.success(Declined)
    _ -> decode.failure(Pending, "ApplicationStatus")
  }
}

/// A Startup's application to a [Demand](#Demand).
pub type Application {
  Application(
    /// The Demand the Startup applied to.
    demand: uuid.Uuid,
    /// The Startup that submitted the application.
    startup: uuid.Uuid,
    /// The current state of the application.
    status: ApplicationStatus,
    /// Timestamp of when the application was created.
    created_at: timestamp.Timestamp,
    /// Timestamp of when the application was last updated.
    updated_at: timestamp.Timestamp,
  )
}

/// Encode an `Application` into JSON.
pub fn application_to_json(application: Application) -> json.Json {
  let Application(demand:, startup:, status:, created_at:, updated_at:) =
    application

  json.object([
    #("demand", internal.uuid_to_json(demand)),
    #("startup", internal.uuid_to_json(startup)),
    #("status", application_status_to_json(status)),
    #("created_at", internal.timestamp_to_json(created_at)),
    #("updated_at", internal.timestamp_to_json(updated_at)),
  ])
}

/// A decoder that decodes `Application` values.
pub fn application_decoder() -> decode.Decoder(Application) {
  use demand <- decode.field("demand", internal.uuid_decoder())
  use startup <- decode.field("startup", internal.uuid_decoder())
  use status <- decode.field("status", application_status_decoder())
  use created_at <- decode.field("created_at", internal.timestamp_decoder())
  use updated_at <- decode.field("updated_at", internal.timestamp_decoder())

  decode.success(Application(
    demand:,
    startup:,
    status:,
    created_at:,
    updated_at:,
  ))
}

/// A decoder that decodes `Status` values.
@internal
pub fn status_decoder() -> decode.Decoder(Status) {
  use variant <- decode.then(decode.string)
  case variant {
    "open" -> decode.success(Open)
    "closed" -> decode.success(Closed)
    "canceled" -> decode.success(Canceled)
    _ -> decode.failure(Open, "Status")
  }
}

/// Encode a `Status` into JSON.
@internal
pub fn status_to_json(status: Status) -> json.Json {
  case status {
    Open -> json.string("open")
    Closed -> json.string("closed")
    Canceled -> json.string("canceled")
  }
}

/// A technological solution requested by a [Company](#Company).
///
/// A demand describes what the Company is looking for.
pub type Demand {
  Demand(
    /// Unique identifier for the demand.
    id: uuid.Uuid,
    /// The Company that created the demand.
    company_id: uuid.Uuid,
    /// A short summary of what the Company needs.
    title: String,
    /// A detailed description of the problem, context, and requirements.
    description: String,
    /// Current lifecycle state of the demand.
    status: Status,
    /// Budget for the demand, or `None` when no budget was set.
    budget: option.Option(Float),
    /// Timestamp of when the demand was created.
    created_at: timestamp.Timestamp,
    /// Timestamp of when the demand was last updated.
    updated_at: timestamp.Timestamp,
  )
}

/// A decoder that decodes `Demand` values.
pub fn decoder() -> decode.Decoder(Demand) {
  use id <- decode.field("id", internal.uuid_decoder())
  use company_id <- decode.field("company_id", internal.uuid_decoder())
  use title <- decode.field("title", decode.string)
  use description <- decode.field("description", decode.string)
  use status <- decode.field("status", status_decoder())
  use created_at <- decode.field("created_at", internal.timestamp_decoder())
  use updated_at <- decode.field("updated_at", internal.timestamp_decoder())

  // The budget of a give demand will considered `null` if:
  //
  // - The field itself is set to null
  // - The field is set to 0.0
  //
  // Negative values are not allowed and will return a decode error.
  //
  use budget <- decode.field(
    "budget",
    decode.optional({
      use value <- decode.then(decode.float)
      case value {
        0.0 -> decode.success(None)
        n if n >. 0.0 && n <=. max_budget -> decode.success(Some(n))
        _ -> decode.failure(None, "valid budget")
      }
    }),
  )

  decode.success(Demand(
    id:,
    company_id:,
    title:,
    description:,
    status:,
    budget: option.flatten(budget),
    created_at:,
    updated_at:,
  ))
}

/// Encode a `Demand` into JSON
pub fn to_json(demand: Demand) -> json.Json {
  let Demand(
    id:,
    company_id:,
    title:,
    description:,
    status:,
    budget:,
    created_at:,
    updated_at:,
  ) = demand

  json.object([
    #("id", internal.uuid_to_json(id)),
    #("company_id", internal.uuid_to_json(company_id)),
    #("title", json.string(title)),
    #("description", json.string(description)),
    #("status", status_to_json(status)),
    #("budget", json.nullable(budget, json.float)),
    #("created_at", internal.timestamp_to_json(created_at)),
    #("updated_at", internal.timestamp_to_json(updated_at)),
  ])
}

/// Search a Demand in the Database using their ID
///
/// ## Examples
///
/// ```gleam
/// let result = demand.get(context.database, id)
///
/// case result {
///   Ok(data) -> wisp.ok()
///   Error(demand.NotFound(_)) -> wisp.not_found()
///   Error(_) -> wisp.internal_server_error()
/// }
/// ```
pub fn get(
  database: pog.Connection,
  id: uuid.Uuid,
) -> Result(Demand, DemandError) {
  use returned <- result.try(
    sql.get(database, id)
    |> result.map_error(DatabaseError),
  )

  use row <- result.map(
    list.first(returned.rows)
    |> result.replace_error(NotFound(id)),
  )

  Demand(
    id: row.id,
    company_id: row.company_id,
    title: row.title,
    description: row.description,
    status: status_from_enum(row.demand_status),
    budget: row.budget,
    created_at: row.created_at,
    updated_at: row.updated_at,
  )
}

/// Convert the sql-generated DemandStatus enum to a valid [Status](#Status) type.
fn status_from_enum(enum: sql.DemandStatus) -> Status {
  case enum {
    sql.OpenDemand -> Open
    sql.ClosedDemand -> Closed
    sql.CanceledDemand -> Canceled
  }
}

/// Sometimes it can be a good idea to check if a Demand exists before
/// performing a query. This middleware returns `Error(NotFound(_))`
/// if a Demand is not registered.
pub fn ensure_exists(
  database: pog.Connection,
  id: uuid.Uuid,
  next: fn() -> Result(a, DemandError),
) -> Result(a, DemandError) {
  use returned <- result.try(
    sql.ensure_exists(database, id)
    |> result.map_error(DatabaseError),
  )

  case list.first(returned.rows) {
    Ok(_) -> next()
    Error(_) -> Error(NotFound(id))
  }
}

/// Get all segments that a Demand is assigned to.
pub fn get_segments(
  database: pog.Connection,
  from id: uuid.Uuid,
) -> Result(List(segment.Segment), DemandError) {
  use returned <- result.map(
    sql.get_segments(database, id)
    |> result.map_error(DatabaseError),
  )

  list.map(returned.rows, fn(row) {
    segment.Segment(id: row.id, name: row.name, description: row.description)
  })
}

/// Assign a Segment to a Demand and returns the assigned Segment if
/// successful. You cannot assign a segment to a demand more than once.
pub fn assign_segment(
  database: pog.Connection,
  id: uuid.Uuid,
  assign segment_id: uuid.Uuid,
) -> Result(segment.Segment, DemandError) {
  use returned <- result.try(case sql.assign_segment(database, id, segment_id) {
    Error(pog.ConstraintViolated(
      constraint: "demand_segment_demand_id_fkey",
      ..,
    )) -> Error(NotFound(id))

    Error(pog.ConstraintViolated(
      constraint: "demand_segment_segment_id_fkey",
      ..,
    )) -> Error(AssignedMissingEntity(segment_id))

    Error(pog.ConstraintViolated(constraint: "demand_segment_pkey", ..)) ->
      Error(AssignmentConflict(segment_id))

    Ok(rows) -> Ok(rows)
    Error(error) -> Error(DatabaseError(error))
  })

  use row <- result.map(
    list.first(returned.rows)
    |> result.replace_error(AssignmentFailure(segment_id)),
  )

  segment.Segment(id: row.id, name: row.name, description: row.description)
}

/// Unassign a segment from a Demand.
pub fn unassign_segment(
  database: pog.Connection,
  id: uuid.Uuid,
  unassign segment_id: uuid.Uuid,
) -> Result(segment.Segment, DemandError) {
  use returned <- result.try(
    sql.unassign_segment(database, id, segment_id)
    |> result.map_error(DatabaseError),
  )

  use row <- result.map(
    list.first(returned.rows)
    |> result.replace_error(AssignmentNotFound(segment_id)),
  )

  segment.Segment(id: row.id, name: row.name, description: row.description)
}

/// Get all expertises that a Demand is assigned to
pub fn get_expertises(
  database: pog.Connection,
  id: uuid.Uuid,
) -> Result(List(expertise.Expertise), DemandError) {
  use returned <- result.map(
    sql.get_expertises(database, id)
    |> result.map_error(DatabaseError),
  )

  list.map(returned.rows, fn(row) {
    expertise.Expertise(
      id: row.id,
      name: row.name,
      description: row.description,
    )
  })
}

/// Convert a [Status](#Status) to its sql-generated counterpart.
fn status_to_enum(status: Status) -> sql.DemandStatus {
  case status {
    Open -> sql.OpenDemand
    Closed -> sql.ClosedDemand
    Canceled -> sql.CanceledDemand
  }
}

/// Register a new demand in the Database
///
/// Pass `option.None` as `budget` to register the demand without a budget.
///
/// ## Examples
///
/// ```gleam
/// let result = demand.register(
///   context.database,
///   company_id: company_id,
///   title: "Need more gleam developers",
///   description: "A lot more of them",
///   status: demand.Open,
///   budget: option.Some(50_000.0),
/// )
///
/// case result {
///   Ok(demand) -> wisp.response(201)
///   Error(demand.InvalidBudget) -> wisp.bad_request()
///   Error(demand.CompanyNotFound(..)) -> wisp.not_found()
///   Error(_) -> wisp.internal_server_error()
/// }
/// ```
///
pub fn register(
  database: pog.Connection,
  company_id company_id: uuid.Uuid,
  title title: String,
  description description: String,
  status status: Status,
  budget budget: Option(Float),
) -> Result(Demand, DemandError) {
  use budget <- result.try(case budget {
    Some(value) if value >. 0.0 -> Ok(Some(value))

    Some(0.0) | None -> Ok(None)
    Some(_) -> Error(InvalidBudget)
  })

  let register_result =
    sql.register(
      database,
      company_id,
      title,
      description,
      status_to_enum(status),
      option.unwrap(budget, 0.0),
    )

  use returned <- result.try(case register_result {
    Error(pog.ConstraintViolated(constraint: "demand_company_id_fkey", ..)) ->
      Error(CompanyNotFound(company_id))

    Error(pog.ConstraintViolated(constraint: "demand_budget_check", ..)) ->
      Error(InvalidBudget)

    Ok(data) -> Ok(data)
    Error(error) -> Error(DatabaseError(error))
  })

  use row <- result.map(
    list.first(returned.rows)
    |> result.replace_error(FailedToRegisterDemand),
  )

  Demand(
    id: row.id,
    company_id: row.company_id,
    title: row.title,
    description: row.description,
    status: status_from_enum(row.demand_status),
    budget: row.budget,
    created_at: row.created_at,
    updated_at: row.updated_at,
  )
}

/// Assign an Expertise to a Demand and returns the assigned Expertise if
/// successful. You cannot assign the same expertise to a demand more
/// than once.
pub fn assign_expertise(
  database: pog.Connection,
  id: uuid.Uuid,
  assign expertise_id: uuid.Uuid,
) -> Result(expertise.Expertise, DemandError) {
  use returned <- result.try(
    case sql.assign_expertise(database, id, expertise_id) {
      Error(pog.ConstraintViolated(
        constraint: "demand_expertise_demand_id_fkey",
        ..,
      )) -> Error(NotFound(id))

      Error(pog.ConstraintViolated(
        constraint: "demand_expertise_expertise_id_fkey",
        ..,
      )) -> Error(AssignedMissingEntity(expertise_id))

      Error(pog.ConstraintViolated(constraint: "demand_expertise_pkey", ..)) ->
        Error(AssignmentConflict(expertise_id))

      Ok(rows) -> Ok(rows)
      Error(error) -> Error(DatabaseError(error))
    },
  )

  use row <- result.map(
    list.first(returned.rows)
    |> result.replace_error(AssignmentFailure(expertise_id)),
  )

  expertise.Expertise(id: row.id, name: row.name, description: row.description)
}

/// Unassign an Expertise from a Demand.
pub fn unassign_expertise(
  database: pog.Connection,
  id: uuid.Uuid,
  unassign expertise_id: uuid.Uuid,
) -> Result(expertise.Expertise, DemandError) {
  use returned <- result.try(
    sql.unassign_expertise(database, id, expertise_id)
    |> result.map_error(DatabaseError),
  )

  use row <- result.map(
    list.first(returned.rows)
    |> result.replace_error(AssignmentNotFound(expertise_id)),
  )

  expertise.Expertise(id: row.id, name: row.name, description: row.description)
}

/// Get all services that a Demand is assigned to
pub fn get_services(
  database: pog.Connection,
  id: uuid.Uuid,
) -> Result(List(service.Service), DemandError) {
  use returned <- result.map(
    sql.get_services(database, id)
    |> result.map_error(DatabaseError),
  )

  list.map(returned.rows, fn(row) {
    service.Service(id: row.id, name: row.name, description: row.description)
  })
}

/// Assign a Service to a Demand and returns the assigned Service if
/// successful. You cannot assign a service to a demand more than once.
pub fn assign_service(
  database: pog.Connection,
  id: uuid.Uuid,
  assign service_id: uuid.Uuid,
) -> Result(service.Service, DemandError) {
  use returned <- result.try(case sql.assign_service(database, id, service_id) {
    Error(pog.ConstraintViolated(
      constraint: "demand_service_demand_id_fkey",
      ..,
    )) -> Error(NotFound(id))

    Error(pog.ConstraintViolated(
      constraint: "demand_service_service_id_fkey",
      ..,
    )) -> Error(AssignedMissingEntity(service_id))

    Error(pog.ConstraintViolated(constraint: "demand_service_pkey", ..)) ->
      Error(AssignmentConflict(service_id))

    Ok(rows) -> Ok(rows)
    Error(error) -> Error(DatabaseError(error))
  })

  use row <- result.map(
    list.first(returned.rows)
    |> result.replace_error(AssignmentFailure(service_id)),
  )

  service.Service(id: row.id, name: row.name, description: row.description)
}

/// Unassign a Service from a Demand.
pub fn unassign_service(
  database: pog.Connection,
  id: uuid.Uuid,
  unassign service_id: uuid.Uuid,
) -> Result(service.Service, DemandError) {
  use returned <- result.try(
    sql.unassign_service(database, id, service_id)
    |> result.map_error(DatabaseError),
  )

  use row <- result.map(
    list.first(returned.rows)
    |> result.replace_error(AssignmentNotFound(service_id)),
  )

  service.Service(id: row.id, name: row.name, description: row.description)
}

/// Get all technologies that a Demand is assigned to
pub fn get_technologies(
  database: pog.Connection,
  id: uuid.Uuid,
) -> Result(List(technology.Technology), DemandError) {
  use returned <- result.map(
    sql.get_technologies(database, id)
    |> result.map_error(DatabaseError),
  )

  list.map(returned.rows, fn(row) {
    technology.Technology(
      id: row.id,
      name: row.name,
      description: row.description,
    )
  })
}

/// Assign a Technology to a Demand and returns the assigned Technology if
/// successful. You cannot assign a technology to a demand more than once.
pub fn assign_technology(
  database: pog.Connection,
  id: uuid.Uuid,
  assign technology_id: uuid.Uuid,
) -> Result(technology.Technology, DemandError) {
  use returned <- result.try(
    case sql.assign_technology(database, id, technology_id) {
      Error(pog.ConstraintViolated(
        constraint: "demand_technology_demand_id_fkey",
        ..,
      )) -> Error(NotFound(id))

      Error(pog.ConstraintViolated(
        constraint: "demand_technology_technology_id_fkey",
        ..,
      )) -> Error(AssignedMissingEntity(technology_id))

      Error(pog.ConstraintViolated(constraint: "demand_technology_pkey", ..)) ->
        Error(AssignmentConflict(technology_id))

      Ok(rows) -> Ok(rows)
      Error(error) -> Error(DatabaseError(error))
    },
  )

  use row <- result.map(
    list.first(returned.rows)
    |> result.replace_error(AssignmentFailure(technology_id)),
  )

  technology.Technology(
    id: row.id,
    name: row.name,
    description: row.description,
  )
}

/// Unassign a Technology from a Demand.
pub fn unassign_technology(
  database: pog.Connection,
  id: uuid.Uuid,
  unassign technology_id: uuid.Uuid,
) -> Result(technology.Technology, DemandError) {
  use returned <- result.try(
    sql.unassign_technology(database, id, technology_id)
    |> result.map_error(DatabaseError),
  )

  use row <- result.map(
    list.first(returned.rows)
    |> result.replace_error(AssignmentNotFound(technology_id)),
  )

  technology.Technology(
    id: row.id,
    name: row.name,
    description: row.description,
  )
}

/// Update a Demand's status
fn do_update_status(
  database: pog.Connection,
  id: uuid.Uuid,
  to status: Status,
) -> Result(Demand, DemandError) {
  use returned <- result.try(
    sql.update_status(database, id, status_to_enum(status))
    |> result.map_error(DatabaseError),
  )

  use row <- result.map(
    list.first(returned.rows)
    |> result.replace_error(NotFound(id)),
  )

  Demand(
    id: row.id,
    company_id: row.company_id,
    title: row.title,
    description: row.description,
    status: status_from_enum(row.demand_status),
    budget: row.budget,
    created_at: row.created_at,
    updated_at: row.updated_at,
  )
}

/// Update a Demand's status to `Open`
///
/// ## Examples
///
/// ```gleam
/// let assert Ok(demand) = demand.open(context.database, id)
///
/// // demand is now marked as open
/// assert demand.status == demand.Open
/// ```
pub fn open(
  database: pog.Connection,
  id: uuid.Uuid,
) -> Result(Demand, DemandError) {
  do_update_status(database, id, to: Open)
}

/// Update a Demand's status to `Closed`
///
/// ## Examples
///
/// ```gleam
/// let assert Ok(demand) = demand.close(context.database, id)
///
/// // demand is now marked as closed
/// assert demand.status == demand.Closed
/// ```
pub fn close(
  database: pog.Connection,
  id: uuid.Uuid,
) -> Result(Demand, DemandError) {
  do_update_status(database, id, to: Closed)
}

/// Update a Demand's status to `Canceled`
///
/// ## Examples
///
/// ```gleam
/// let assert Ok(demand) = demand.cancel(context.database, id)
///
/// // demand is now marked as canceled
/// assert demand.status == demand.Canceled
/// ```
pub fn cancel(
  database: pog.Connection,
  id: uuid.Uuid,
) -> Result(Demand, DemandError) {
  do_update_status(database, id, to: Canceled)
}

/// Updates a Demand's information.
/// Passing `option.None` leaves a field unchanged, including `new_budget`.
///
/// ## Examples
///
/// ```gleam
/// let result = demand.update(
///   context.database,
///   id,
///   new_title: option.Some("Need more Odin developers"),
///   new_description: option.None,
///   new_budget: option.None,
/// )
///
/// case result {
///   Ok(demand) -> handle_data(demand)
///   Error(demand.InvalidBudget) -> wisp.bad_request()
///   Error(demand.NotFound(_)) -> wisp.not_found()
///   Error(_) -> wisp.internal_server_error()
/// }
/// ```
pub fn update(
  database: pog.Connection,
  id: uuid.Uuid,
  new_title title: Option(String),
  new_description description: Option(String),
  new_budget budget: option.Option(Float),
) -> Result(Demand, DemandError) {
  use budget <- result.try(case budget {
    Some(n) if n >. 0.0 && n <=. max_budget -> Ok(Some(n))

    Some(0.0) | None -> Ok(None)
    Some(_) -> Error(InvalidBudget)
  })

  let query_result =
    sql.update(
      database,
      id,
      option.unwrap(title, or: ""),
      option.unwrap(description, or: ""),
      option.unwrap(budget, or: 0.0),
    )

  use returned <- result.try(case query_result {
    Error(pog.ConstraintViolated(constraint: "demand_budget_check", ..)) ->
      Error(InvalidBudget)

    Ok(data) -> Ok(data)
    Error(error) -> Error(DatabaseError(error))
  })

  use row <- result.map(
    list.first(returned.rows)
    |> result.replace_error(NotFound(id)),
  )

  Demand(
    id: row.id,
    company_id: row.company_id,
    title: row.title,
    description: row.description,
    status: status_from_enum(row.demand_status),
    budget: row.budget,
    created_at: row.created_at,
    updated_at: row.updated_at,
  )
}

/// Remove a Demand from the Database
///
/// ## Examples
///
/// ```gleam
/// let result = demand.delete(context.database, id)
///
/// case result {
///   Ok(deleted) -> handle_data(deleted)
///   Error(demand.NotFound(_)) -> wisp.not_found()
///   Error(_) -> wisp.internal_server_error()
/// }
/// ```
pub fn delete(
  database: pog.Connection,
  id: uuid.Uuid,
) -> Result(Demand, DemandError) {
  use returned <- result.try(
    sql.delete(database, id)
    |> result.map_error(DatabaseError),
  )

  use row <- result.map(
    list.first(returned.rows)
    |> result.replace_error(NotFound(id)),
  )

  Demand(
    id: row.id,
    company_id: row.company_id,
    title: row.title,
    description: row.description,
    status: status_from_enum(row.demand_status),
    budget: row.budget,
    created_at: row.created_at,
    updated_at: row.updated_at,
  )
}

/// Accept a Startup's [Application](#Application) to a Demand and return the
/// updated application.
///
/// The application is set to `accepted` regardless of its previous status, so
/// accepting an already accepted application only refreshes `updated_at`, while
/// accepting a declined application reverses the previous decision. Declining
/// it later reverses it again.
///
/// `Error(ApplicationNotFound(..))` is returned only when no application exists
/// for the given Demand and Startup.
///
/// The Demand's status is not checked, so accepting an application on a
/// `closed` or `canceled` Demand is allowed. Callers that only want to accept
/// applications while the Demand is `open` should check its status first.
///
/// ## Examples
///
/// ```gleam
/// let result = demand.accept_application(
///   context.database,
///   demand.id,
///   from: startup.id,
/// )
///
/// case result {
///   Ok(application) -> wisp.ok()
///   Error(demand.ApplicationNotFound(..)) -> wisp.not_found()
///   Error(_) -> wisp.internal_server_error()
/// }
/// ```
pub fn accept_application(
  database: pog.Connection,
  id: uuid.Uuid,
  from startup: uuid.Uuid,
) -> Result(Application, DemandError) {
  use returned <- result.try(
    sql.accept_application(database, id, startup)
    |> result.map_error(DatabaseError),
  )

  use row <- result.map(
    list.first(returned.rows)
    |> result.replace_error(ApplicationNotFound(demand: id, startup:)),
  )

  let status = case row.application_status {
    sql.AcceptedApplication -> Accepted
    sql.PendingApplication -> Pending
    sql.DeclinedApplication -> Declined
  }

  Application(
    demand: row.demand_id,
    startup: row.startup_id,
    status:,
    created_at: row.created_at,
    updated_at: row.updated_at,
  )
}

/// Decline a Startup's [Application](#Application) to a Demand and return the
/// updated application.
///
/// The application is set to `declined` regardless of its previous status, so
/// declining an already declined application only refreshes `updated_at`, while
/// declining an accepted application reverses the previous decision. Accepting
/// it later reverses it again.
///
/// `Error(ApplicationNotFound(..))` is returned only when no application exists
/// for the given Demand and Startup.
///
/// A declined application is kept in the Database, so the Startup cannot apply
/// to the same Demand again while the row exists. The Demand's status is not
/// checked, so declining an application on a `closed` or `canceled` Demand is
/// allowed.
///
/// ## Examples
///
/// ```gleam
/// let result = demand.decline_application(
///   context.database,
///   demand.id,
///   from: startup.id,
/// )
///
/// case result {
///   Ok(application) -> wisp.ok()
///   Error(demand.ApplicationNotFound(..)) -> wisp.not_found()
///   Error(_) -> wisp.internal_server_error()
/// }
/// ```
pub fn decline_application(
  database: pog.Connection,
  id: uuid.Uuid,
  from startup: uuid.Uuid,
) -> Result(Application, DemandError) {
  use returned <- result.try(
    sql.decline_application(database, id, startup)
    |> result.map_error(DatabaseError),
  )

  use row <- result.map(
    list.first(returned.rows)
    |> result.replace_error(ApplicationNotFound(demand: id, startup:)),
  )

  Application(
    demand: row.demand_id,
    startup: row.startup_id,
    status: application_from_enum(row.application_status),
    created_at: row.created_at,
    updated_at: row.updated_at,
  )
}

/// Convert the sql-generated DemandApplicationStatus enum to a valid
/// [ApplicationStatus](#ApplicationStatus) type.
fn application_from_enum(
  enum: sql.DemandApplicationStatus,
) -> ApplicationStatus {
  case enum {
    sql.AcceptedApplication -> Accepted
    sql.PendingApplication -> Pending
    sql.DeclinedApplication -> Declined
  }
}

/// Get all [Application](#Application)s to a Demand.
///
/// Applications are returned in every status: `pending`, `accepted`, and
/// `declined`. An empty list is returned when the Demand has no applications or
/// does not exist.
///
/// ## Examples
///
/// ```gleam
/// case demand.get_applications(context.database, demand.id) {
///   Ok(data) -> wisp.ok()
///   Error(_) -> wisp.internal_server_error()
/// }
/// ```
pub fn get_applications(
  database: pog.Connection,
  from id: uuid.Uuid,
) -> Result(List(Application), DemandError) {
  use returned <- result.map(
    sql.get_applications(database, id)
    |> result.map_error(DatabaseError),
  )

  list.map(returned.rows, fn(row) {
    Application(
      demand: row.demand_id,
      startup: row.startup_id,
      status: application_from_enum(row.application_status),
      created_at: row.created_at,
      updated_at: row.updated_at,
    )
  })
}

/// Fetch all applications submitted by a [Startup](startup.html#Startup).
pub fn get_startup_applications(
  database: pog.Connection,
  from startup_id: uuid.Uuid,
) -> Result(List(Application), DemandError) {
  use returned <- result.map(
    sql.get_startup_applications(database, startup_id)
    |> result.map_error(DatabaseError),
  )

  list.map(returned.rows, fn(row) {
    Application(
      demand: row.demand_id,
      startup: row.startup_id,
      status: application_from_enum(row.application_status),
      created_at: row.created_at,
      updated_at: row.updated_at,
    )
  })
}

/// Get all available open [Demand](#Demand)s.
///
/// ## Examples
///
/// ```gleam
/// let result =
///   demand.browse_open_demands(context.database, limit: 200, offset: 0)
///
/// case result {
///   Ok(data) -> wisp.ok()
///   Error(_) -> wisp.internal_server_error()
/// }
/// ```
pub fn browse_open_demands(
  database: pog.Connection,
  limit limit: Int,
  offset offset: Int,
) -> Result(List(Demand), DemandError) {
  use returned <- result.map(
    sql.browse_open_demands(database, limit, offset)
    |> result.map_error(DatabaseError),
  )

  list.map(returned.rows, fn(row) {
    Demand(
      id: row.id,
      company_id: row.company_id,
      title: row.title,
      description: row.description,
      status: status_from_enum(row.demand_status),
      budget: row.budget,
      created_at: row.created_at,
      updated_at: row.updated_at,
    )
  })
}

/// Remove a demand's budget, setting it to null.
///
/// ## Examples
///
/// ```gleam
/// case demand.remove_budget(context.database, id) {
///   Ok(updated) -> wisp.ok()
///   Error(demand.NotFound(_)) -> wisp.not_found()
///   Error(_) -> wisp.internal_server_error()
/// }
/// ```
pub fn remove_budget(
  database: pog.Connection,
  id: uuid.Uuid,
) -> Result(Demand, DemandError) {
  use returned <- result.try(
    sql.remove_budget(database, id)
    |> result.map_error(DatabaseError),
  )

  use row <- result.map(
    list.first(returned.rows)
    |> result.replace_error(NotFound(id)),
  )

  Demand(
    id: row.id,
    company_id: row.company_id,
    title: row.title,
    description: row.description,
    status: status_from_enum(row.demand_status),
    budget: row.budget,
    created_at: row.created_at,
    updated_at: row.updated_at,
  )
}

/// Updates a demand's budget, it needs to be a positive value.
///
/// ## Examples
///
/// ```gleam
/// case demand.update_budget(context.database, id, value) {
///   Ok(updated) -> wisp.ok()
///   Error(demand.InvalidBudget) -> wisp.response(400)
///   Error(demand.NotFound(_)) -> wisp.not_found()
///   Error(_) -> wisp.internal_server_error()
/// }
/// ```
pub fn update_budget(
  database: pog.Connection,
  id: uuid.Uuid,
  budget: Float,
) -> Result(Demand, DemandError) {
  // If the budget set to 0, we can just set it to NULL
  use <- bool.guard(budget == 0.0, return: remove_budget(database, id))

  // Check if its between the constraints
  use <- bool.guard(
    budget <. 0.0 || budget >. max_budget,
    return: Error(InvalidBudget),
  )

  use returned <- result.try(case sql.update_budget(database, id, budget) {
    Error(pog.ConstraintViolated(constraint: "demand_budget_check", ..)) ->
      Error(InvalidBudget)

    Ok(data) -> Ok(data)
    Error(error) -> Error(DatabaseError(error))
  })

  use row <- result.map(
    list.first(returned.rows)
    |> result.replace_error(NotFound(id)),
  )

  Demand(
    id: row.id,
    company_id: row.company_id,
    title: row.title,
    description: row.description,
    status: status_from_enum(row.demand_status),
    budget: row.budget,
    created_at: row.created_at,
    updated_at: row.updated_at,
  )
}

pub fn set_unlocked_full_list(
  database: pog.Connection,
  demand_id: uuid.Uuid,
  unlocked: Bool,
) -> Result(Bool, DemandError) {
  let sql_query =
    "UPDATE public.demand
     SET unlocked_full_list = $2, updated_at = NOW()
     WHERE id = $1::uuid
     RETURNING unlocked_full_list;"

  let row_decoder = decode.at([0], decode.bool)

  use returned <- result.try(
    pog.query(sql_query)
    |> pog.parameter(pog.text(uuid.to_string(demand_id)))
    |> pog.parameter(pog.bool(unlocked))
    |> pog.returning(row_decoder)
    |> pog.execute(database)
    |> result.map_error(DatabaseError),
  )

  list.first(returned.rows)
  |> result.replace_error(NotFound(demand_id))
}

pub fn list_unlocked_demand_ids(
  database: pog.Connection,
  company_id: uuid.Uuid,
) -> Result(List(uuid.Uuid), DemandError) {
  let sql_query =
    "SELECT id
     FROM public.demand
     WHERE company_id = $1::uuid AND unlocked_full_list = TRUE;"

  let row_decoder = {
    use bit_array <- decode.field(0, decode.bit_array)
    case uuid.from_bit_array(bit_array) {
      Ok(id) -> decode.success(id)
      Error(_) -> decode.failure(uuid.v7(), "uuid")
    }
  }

  use returned <- result.map(
    pog.query(sql_query)
    |> pog.parameter(pog.text(uuid.to_string(company_id)))
    |> pog.returning(row_decoder)
    |> pog.execute(database)
    |> result.map_error(DatabaseError),
  )

  returned.rows
}
