import gleam/dynamic/decode
import gleam/http
import gleam/http/request
import gleam/http/response
import gleam/int
import gleam/json
import gleam/list
import gleam/option.{None, Some}
import gleam/set
import gleam/uri
import server/admin
import server/cnpj
import server/company
import server/connection
import server/demand
import server/dummy
import server/email
import server/expertise
import server/internal
import server/lgpd
import server/segment
import server/service
import server/startup
import server/technology
import server/web
import server_test
import wisp.{type Response}
import wisp/simulate
import youid/uuid

/// Panics if the Response body is valid JSON
///
/// ## Examples
///
/// ```gleam
/// let response = web.handle_request(request, context)
/// expect_json(response)
/// ```
///
fn expect_json(response: Response) -> Nil {
  let content_type = response.get_header(response, "content-type")
  assert content_type == Ok("application/json; charset=utf-8")

  Nil
}

pub fn html_document_test() -> Nil {
  use context <- server_test.with_context()

  let response =
    simulate.browser_request(http.Get, "/")
    |> web.handle_request(context)

  assert response.status == 200
  let content_type = list.key_find(response.headers, "content-type")
  assert content_type == Ok("text/html; charset=utf-8")

  Nil
}

pub fn not_found_test() -> Nil {
  use context <- server_test.with_context()

  let response =
    simulate.browser_request(http.Get, "/api/wibble")
    |> web.handle_request(context)

  assert response.status == 404
}

pub fn healthcheck_test() -> Nil {
  use context <- server_test.with_context()

  let response =
    simulate.browser_request(http.Get, "/api/healthcheck")
    |> web.handle_request(context)

  assert response.status == 200
}

pub fn get_startup_by_id_test() -> Nil {
  use context <- server_test.with_context()

  let startup = dummy.new_startup(context.database)
  let id = uuid.to_string(startup.id)

  let response =
    simulate.browser_request(http.Get, "/api/startup/" <> id)
    |> web.handle_request(context)

  assert response.status == 200
  expect_json(response)

  let body = simulate.read_body(response)
  let assert Ok(found) = json.parse(body, startup.decoder())

  assert startup == found as "return correct startup"

  Nil
}

/// Querying a missing Startup should return 404 Not Found
pub fn get_missing_startup_by_id_test() -> Nil {
  use context <- server_test.with_context()

  let id = uuid.v7_string()
  let response =
    simulate.browser_request(http.Get, "/api/startup/" <> id)
    |> web.handle_request(context)

  assert response.status == 404

  Nil
}

/// Path paramether needs to be a valid UUID V7
pub fn get_startup_by_invalid_id_test() -> Nil {
  use context <- server_test.with_context()

  let response =
    //                                                     vvvvvv
    simulate.browser_request(http.Get, "/api/startup/" <> "wibble")
    |> web.handle_request(context)

  assert response.status == 400

  Nil
}

pub fn handle_login_startup_test() -> Nil {
  use context <- server_test.with_context()

  let startup = dummy.new_startup(context.database)

  let body =
    json.object([
      #("session", json.string("startup")),
      #("email", json.string(email.to_string(startup.email))),
      #("password", json.string(dummy.password)),
    ])

  let response =
    simulate.browser_request(http.Post, "/api/auth/login")
    |> simulate.json_body(body)
    |> web.handle_request(context)

  assert response.status == 200
  expect_json(response)

  let assert Ok(cookie) =
    response.get_cookies(response)
    |> list.key_find(web.session_cookie)

  assert cookie != ""

  // response must contain startup data
  let body = simulate.read_body(response)
  let assert Ok(returned) = json.parse(body, startup.decoder())

  // return correct startup
  assert returned.id == startup.id

  Nil
}

pub fn handle_login_company_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)

  let body =
    json.object([
      #("session", json.string("company")),
      #("email", json.string(email.to_string(company.email))),
      #("password", json.string(dummy.password)),
    ])

  let response =
    simulate.browser_request(http.Post, "/api/auth/login")
    |> simulate.json_body(body)
    |> web.handle_request(context)

  assert response.status == 200
  expect_json(response)

  let assert Ok(cookie) =
    response.get_cookies(response)
    |> list.key_find(web.session_cookie)

  assert cookie != ""

  // response must contain startup data
  let body = simulate.read_body(response)
  let assert Ok(returned) = json.parse(body, company.decoder())

  // return correct company
  assert returned.id == company.id

  Nil
}

pub fn handle_login_missing_startup_test() -> Nil {
  use context <- server_test.with_context()

  let body =
    json.object([
      #("session", json.string("startup")),
      #("email", json.string("user@email.com")),
      #("password", json.string(dummy.password)),
    ])

  let response =
    simulate.browser_request(http.Post, "/api/auth/login")
    |> simulate.json_body(body)
    |> web.handle_request(context)

  // We return 401 instead of 404, because we dont want an attacker to know that
  // an email is registered in the database.
  assert response.status == 401

  Nil
}

pub fn handle_login_admin_test() -> Nil {
  use context <- server_test.with_context()
  let admin = dummy.new_admin(context.database)

  let body =
    json.object([
      #("session", json.string("admin")),
      #("email", json.string(email.to_string(admin.email))),
      #("password", json.string(dummy.password)),
    ])

  let response =
    simulate.browser_request(http.Post, "/api/auth/login")
    |> simulate.json_body(body)
    |> web.handle_request(context)

  assert response.status == 200
  expect_json(response)

  let assert Ok(cookie) =
    response.get_cookies(response)
    |> list.key_find(web.session_cookie)

  assert cookie != ""

  // response must contain startup data
  let body = simulate.read_body(response)
  let assert Ok(returned) = json.parse(body, admin.decoder())

  // return correct admin id
  assert returned.id == admin.id

  Nil
}

pub fn handle_login_missing_admin_test() -> Nil {
  use context <- server_test.with_context()

  let body =
    json.object([
      #("session", json.string("admin")),
      #("email", json.string("user@email.com")),
      #("password", json.string(dummy.password)),
    ])

  let response =
    simulate.browser_request(http.Post, "/api/auth/login")
    |> simulate.json_body(body)
    |> web.handle_request(context)

  // We return 401 instead of 404, because we dont want an attacker to know that
  // an email is registered in the database.
  assert response.status == 401

  Nil
}

pub fn get_startup_segments_test() -> Nil {
  use context <- server_test.with_context()

  // Startup
  let startup = dummy.new_startup(context.database)

  // First segment
  let segment_a = dummy.new_segment(context.database)

  let assert Ok(_) =
    startup.assign_segment(context.database, startup.id, assign: segment_a.id)

  // Second segment
  let segment_b = dummy.new_segment(context.database)

  let assert Ok(_) =
    startup.assign_segment(context.database, startup.id, assign: segment_b.id)

  // request
  let id = uuid.to_string(startup.id)
  let response =
    simulate.browser_request(http.Get, "/api/startup/" <> id <> "/segment")
    |> web.handle_request(context)

  assert response.status == 200
  expect_json(response)

  let body = simulate.read_body(response)

  let assert Ok(returned) = json.parse(body, decode.list(segment.decoder()))
  assert returned == [segment_a, segment_b]

  Nil
}

pub fn get_startup_services_test() -> Nil {
  use context <- server_test.with_context()

  // Startup
  let startup = dummy.new_startup(context.database)

  // First service
  let service_a = dummy.new_service(context.database)
  let assert Ok(_) =
    startup.assign_service(context.database, startup.id, assign: service_a.id)

  // Second service
  let service_b = dummy.new_service(context.database)
  let assert Ok(_) =
    startup.assign_service(context.database, startup.id, assign: service_b.id)

  // request
  let id = uuid.to_string(startup.id)
  let response =
    simulate.browser_request(http.Get, "/api/startup/" <> id <> "/service")
    |> web.handle_request(context)

  assert response.status == 200
  expect_json(response)

  let body = simulate.read_body(response)

  let assert Ok(returned) = json.parse(body, decode.list(service.decoder()))
  assert returned == [service_a, service_b]

  Nil
}

pub fn get_startup_technologies_test() -> Nil {
  use context <- server_test.with_context()

  // Startup
  let startup = dummy.new_startup(context.database)

  // First technology
  let technology_a = dummy.new_technology(context.database)

  let assert Ok(_) =
    startup.assign_technology(
      context.database,
      startup.id,
      assign: technology_a.id,
    )

  // Second technology
  let technology_b = dummy.new_technology(context.database)

  let assert Ok(_) =
    startup.assign_technology(
      context.database,
      startup.id,
      assign: technology_b.id,
    )

  // request
  let id = uuid.to_string(startup.id)
  let response =
    simulate.browser_request(http.Get, "/api/startup/" <> id <> "/technology")
    |> web.handle_request(context)

  assert response.status == 200
  expect_json(response)

  let body = simulate.read_body(response)

  let assert Ok(returned) = json.parse(body, decode.list(technology.decoder()))
  assert returned == [technology_a, technology_b]

  Nil
}

pub fn get_startup_expertises_test() -> Nil {
  use context <- server_test.with_context()

  // Startup
  let startup = dummy.new_startup(context.database)

  // First expertise
  let expertise_a = dummy.new_expertise(context.database)

  let assert Ok(_) =
    startup.assign_expertise(
      context.database,
      startup.id,
      assign: expertise_a.id,
    )

  // Second expertise
  let expertise_b = dummy.new_expertise(context.database)

  let assert Ok(_) =
    startup.assign_expertise(
      context.database,
      startup.id,
      assign: expertise_b.id,
    )

  // request
  let id = uuid.to_string(startup.id)
  let response =
    simulate.browser_request(http.Get, "/api/startup/" <> id <> "/expertise")
    |> web.handle_request(context)

  assert response.status == 200
  expect_json(response)

  let body = simulate.read_body(response)

  let assert Ok(returned) = json.parse(body, decode.list(expertise.decoder()))
  assert returned == [expertise_a, expertise_b]

  Nil
}

pub fn get_many_startups_test() -> Nil {
  use context <- server_test.with_context()
  let max = 6

  let startups = dummy.many(max, fn() { dummy.new_startup(context.database) })

  let response =
    simulate.browser_request(http.Get, "/api/startup")
    |> request.set_query([#("limit", int.to_string(max)), #("offset", "0")])
    |> web.handle_request(context)

  assert response.status == 200
  expect_json(response)

  let body = simulate.read_body(response)
  let assert Ok(returned) = json.parse(body, decode.list(startup.decoder()))

  let returned = set.from_list(returned)
  let startups = set.from_list(startups)
  assert set.difference(startups, returned) |> set.to_list() == []

  Nil
}

pub fn get_many_startups_missing_query_test() -> Nil {
  use context <- server_test.with_context()

  let response =
    simulate.browser_request(http.Get, "/api/startup")
    |> web.handle_request(context)

  assert response.status == 400

  Nil
}

pub fn get_many_startups_invalid_query_test() -> Nil {
  use context <- server_test.with_context()

  let response =
    simulate.browser_request(http.Get, "/api/startup")
    |> request.set_query([#("limit", "wibble"), #("offset", "0")])
    //                                ^^
    |> web.handle_request(context)

  assert response.status == 400

  Nil
}

pub fn get_many_startups_incomplete_query_test() -> Nil {
  use context <- server_test.with_context()

  // No offset
  let response =
    simulate.browser_request(http.Get, "/api/startup")
    |> request.set_query([#("limit", "1")])
    |> web.handle_request(context)
  assert response.status == 400

  // Missing "limit" query
  let response =
    simulate.browser_request(http.Get, "/api/startup")
    |> request.set_query([#("offset", "0")])
    |> web.handle_request(context)
  assert response.status == 400

  Nil
}

pub fn require_session_test() -> Nil {
  use context <- server_test.with_context()
  let startup = dummy.new_startup(context.database)

  let handle_request = fn(request) {
    let request = dummy.with_startup_session(request, context, startup)
    use _ <- web.require_session(request)
    wisp.ok()
  }

  let response =
    simulate.browser_request(http.Get, "/")
    |> handle_request

  assert response.status == 200

  Nil
}

pub fn require_startup_session_test() -> Nil {
  use context <- server_test.with_context()
  let startup = dummy.new_startup(context.database)

  let handle_request = fn(request) {
    let request = dummy.with_startup_session(request, context, startup)
    use _ <- web.require_startup_session(request)
    wisp.ok()
  }

  let response =
    simulate.browser_request(http.Get, "/")
    |> handle_request

  assert response.status == 200

  Nil
}

pub fn require_company_session_test() -> Nil {
  use context <- server_test.with_context()
  let company = dummy.new_company(context.database)

  let handle_request = fn(request) {
    let request = dummy.with_company_session(request, context, company)
    use _ <- web.require_company_session(request)
    wisp.ok()
  }

  let response =
    simulate.browser_request(http.Get, "/")
    |> handle_request

  assert response.status == 200

  Nil
}

pub fn require_admin_session_test() -> Nil {
  use context <- server_test.with_context()
  let admin = dummy.new_admin(context.database)

  let handle_request = fn(request) {
    let request = dummy.with_admin_session(request, context, admin)
    use _ <- web.require_admin_session(request)
    wisp.ok()
  }

  let response =
    simulate.browser_request(http.Get, "/")
    |> handle_request

  assert response.status == 200

  Nil
}

pub fn require_session_missing_token_test() -> Nil {
  let handle_request = fn(request) {
    use _ <- web.require_session(request)
    wisp.ok()
  }

  let response =
    simulate.request(http.Get, "/")
    |> handle_request

  assert response.status == 401

  Nil
}

pub fn restore_session_test() -> Nil {
  use context <- server_test.with_context()

  let startup = dummy.new_startup(context.database)
  let response =
    simulate.browser_request(http.Get, "/api/auth/restore")
    |> dummy.with_startup_session(context, startup)
    |> web.handle_request(context)

  assert response.status == 200
  expect_json(response)

  let body = simulate.read_body(response)
  let assert Ok(returned) = json.parse(body, startup.decoder())

  assert returned == startup

  Nil
}

pub fn restore_session_missing_token_test() -> Nil {
  use context <- server_test.with_context()

  let response =
    simulate.browser_request(http.Get, "/api/auth/restore")
    |> web.handle_request(context)

  assert response.status == 401

  Nil
}

pub fn register_startup_test() -> Nil {
  use context <- server_test.with_context()

  let body =
    json.object([
      #("name", json.string("critic level")),
      #("email", json.string("user@email.com")),
      #("password", json.string("wibble")),
      #("cnpj", json.string("12345678901234")),
      #("stage", json.string("traction")),
      #("description", json.string("muito legal")),
      #("city", json.string("Recife")),
      #("state", json.string("PE")),
      #("website", json.string("https://criticlevel.dev")),
    ])

  let response =
    simulate.browser_request(http.Post, "/api/startup")
    |> simulate.json_body(body)
    |> web.handle_request(context)

  assert response.status == 201
  expect_json(response)

  let body = simulate.read_body(response)
  let assert Ok(_) = json.parse(body, startup.decoder())

  Nil
}

pub fn register_startup_email_conflict_test() -> Nil {
  use context <- server_test.with_context()

  let startup = dummy.new_startup(context.database)
  let body =
    json.object([
      #("name", json.string("critic level")),
      #("email", json.string(email.to_string(startup.email))),
      #("password", json.string("wibble")),
      #("cnpj", json.string("12345678901234")),
      #("stage", json.string("traction")),
      #("description", json.string("muito legal")),
      #("city", json.string("Recife")),
      #("state", json.string("PE")),
      #("website", json.string("https://criticlevel.dev")),
    ])

  let response =
    simulate.browser_request(http.Post, "/api/startup")
    |> simulate.json_body(body)
    |> web.handle_request(context)

  assert response.status == 409

  Nil
}

pub fn register_startup_cnpj_conflict_test() -> Nil {
  use context <- server_test.with_context()

  let startup = dummy.new_startup(context.database)
  let body =
    json.object([
      #("name", json.string("critic level")),
      #("email", json.string("user@email.com")),
      #("password", json.string("wibble")),
      #("cnpj", json.string(cnpj.to_string(startup.cnpj))),
      #("stage", json.string("traction")),
      #("description", json.string("muito legal")),
      #("city", json.string("Recife")),
      #("state", json.string("PE")),
      #("website", json.string("https://criticlevel.dev")),
    ])

  let response =
    simulate.browser_request(http.Post, "/api/startup")
    |> simulate.json_body(body)
    |> web.handle_request(context)

  assert response.status == 409

  Nil
}

pub fn update_startup_test() -> Nil {
  use context <- server_test.with_context()

  let startup = dummy.new_startup(context.database)

  let new_name = "Virada no Cafe"
  let new_description = "Inovacao periferica que transforma"
  let new_city = "Olinda"
  let new_state = "Pernambuco"
  let new_email = dummy.new_email()
  let new_cnpj = dummy.new_cnpj()
  let assert Ok(new_website) = uri.parse("https://viradanocafe.com")

  let body =
    json.object([
      #("name", json.string(new_name)),
      #("description", json.string(new_description)),
      #("city", json.string(new_city)),
      #("state", json.string(new_state)),
      #("website", json.string(uri.to_string(new_website))),
      #("stage", json.string("scaling")),
      #("email", email.to_json(new_email)),
      #("cnpj", cnpj.to_json(new_cnpj)),
    ])

  let endpoint = "/api/startup/" <> uuid.to_string(startup.id)
  let response =
    simulate.browser_request(http.Patch, endpoint)
    |> simulate.json_body(body)
    |> dummy.with_startup_session(context, startup)
    |> web.handle_request(context)

  assert response.status == 200
  expect_json(response)

  let body = simulate.read_body(response)
  let assert Ok(returned) = json.parse(body, startup.decoder())

  assert returned.id == startup.id
  assert returned.name == new_name
  assert returned.description == new_description
  assert returned.city == new_city
  assert returned.state == new_state
  assert returned.website == new_website
  assert returned.stage == startup.Scaling
  assert returned.email == new_email
  assert returned.cnpj == new_cnpj
  assert returned.created_at == startup.created_at
  assert returned.is_active == startup.is_active

  Nil
}

pub fn update_startup_partial_test() -> Nil {
  use context <- server_test.with_context()

  let startup = dummy.new_startup(context.database)
  let new_name = "Virada no Cafe"

  let body = json.object([#("name", json.string(new_name))])

  let endpoint = "/api/startup/" <> uuid.to_string(startup.id)
  let response =
    simulate.browser_request(http.Patch, endpoint)
    |> simulate.json_body(body)
    |> dummy.with_startup_session(context, startup)
    |> web.handle_request(context)

  assert response.status == 200
  expect_json(response)

  let body = simulate.read_body(response)
  let assert Ok(returned) = json.parse(body, startup.decoder())

  assert returned.id == startup.id
  assert returned.name == new_name
  assert returned.description == startup.description
  assert returned.city == startup.city
  assert returned.state == startup.state
  assert returned.website == startup.website
  assert returned.stage == startup.stage
  assert returned.email == startup.email
  assert returned.cnpj == startup.cnpj

  Nil
}

pub fn update_startup_ignores_empty_strings_test() -> Nil {
  use context <- server_test.with_context()

  let startup = dummy.new_startup(context.database)

  let body =
    json.object([
      #("name", json.string("")),
      #("description", json.string("")),
      #("city", json.string("")),
      #("state", json.string("")),
      #("website", json.string("")),
    ])

  let endpoint = "/api/startup/" <> uuid.to_string(startup.id)
  let response =
    simulate.browser_request(http.Patch, endpoint)
    |> simulate.json_body(body)
    |> dummy.with_startup_session(context, startup)
    |> web.handle_request(context)

  assert response.status == 200
  expect_json(response)

  let body = simulate.read_body(response)
  let assert Ok(returned) = json.parse(body, startup.decoder())

  assert returned.id == startup.id
  assert returned.name == startup.name
  assert returned.description == startup.description
  assert returned.city == startup.city
  assert returned.state == startup.state
  assert returned.website == startup.website

  Nil
}

pub fn update_startup_invalid_json_test() -> Nil {
  use context <- server_test.with_context()

  let startup = dummy.new_startup(context.database)

  let endpoint = "/api/startup/" <> uuid.to_string(startup.id)
  let response =
    simulate.browser_request(http.Patch, endpoint)
    |> simulate.string_body("{not valid json")
    |> request.set_header("content-type", "application/json")
    |> dummy.with_startup_session(context, startup)
    |> web.handle_request(context)

  assert response.status == 400

  Nil
}

pub fn update_startup_invalid_id_test() -> Nil {
  use context <- server_test.with_context()

  let startup = dummy.new_startup(context.database)
  let response =
    simulate.browser_request(http.Patch, "/api/startup/wibble")
    |> simulate.json_body(json.object([]))
    |> dummy.with_startup_session(context, startup)
    |> web.handle_request(context)

  assert response.status == 400

  Nil
}

pub fn update_missing_startup_test() -> Nil {
  use context <- server_test.with_context()

  let startup = dummy.new_startup(context.database)
  let endpoint = "/api/startup/" <> uuid.v7_string()
  let response =
    simulate.browser_request(http.Patch, endpoint)
    |> simulate.json_body(json.object([]))
    |> dummy.with_startup_session(context, startup)
    |> web.handle_request(context)

  assert response.status == 403

  Nil
}

pub fn update_startup_email_conflict_test() -> Nil {
  use context <- server_test.with_context()

  let startup = dummy.new_startup(context.database)
  let other = dummy.new_startup(context.database)

  let body = json.object([#("email", email.to_json(other.email))])

  let endpoint = "/api/startup/" <> uuid.to_string(startup.id)
  let response =
    simulate.browser_request(http.Patch, endpoint)
    |> simulate.json_body(body)
    |> dummy.with_startup_session(context, startup)
    |> web.handle_request(context)

  assert response.status == 409

  Nil
}

pub fn update_startup_cnpj_conflict_test() -> Nil {
  use context <- server_test.with_context()

  let startup = dummy.new_startup(context.database)
  let other = dummy.new_startup(context.database)

  let body = json.object([#("cnpj", cnpj.to_json(other.cnpj))])

  let endpoint = "/api/startup/" <> uuid.to_string(startup.id)
  let response =
    simulate.browser_request(http.Patch, endpoint)
    |> simulate.json_body(body)
    |> dummy.with_startup_session(context, startup)
    |> web.handle_request(context)

  assert response.status == 409

  Nil
}

pub fn update_startup_invalid_fields_test() -> Nil {
  use context <- server_test.with_context()

  let startup = dummy.new_startup(context.database)
  let endpoint = "/api/startup/" <> uuid.to_string(startup.id)

  let invalid_bodies = [
    json.object([#("stage", json.string("wibble"))]),
    json.object([#("email", json.string("not-an-email"))]),
    json.object([#("cnpj", json.string("123"))]),
  ]

  list.each(invalid_bodies, fn(body) {
    let response =
      simulate.browser_request(http.Patch, endpoint)
      |> simulate.json_body(body)
      |> dummy.with_startup_session(context, startup)
      |> web.handle_request(context)

    assert response.status == 400
  })

  Nil
}

pub fn refresh_session_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)
  let response =
    simulate.browser_request(http.Get, "/api/auth/refresh")
    |> dummy.with_company_session(context, company)
    |> web.handle_request(context)

  assert response.status == 204

  let assert Ok(_) =
    response.get_cookies(response)
    |> list.key_find(web.session_cookie)

  Nil
}

pub fn refresh_session_missing_token_test() -> Nil {
  use context <- server_test.with_context()

  let response =
    simulate.browser_request(http.Get, "/api/auth/refresh")
    |> web.handle_request(context)

  // Missing token
  assert response.status == 401

  Nil
}

pub fn assign_segment_to_startup_test() -> Nil {
  use context <- server_test.with_context()

  let startup = dummy.new_startup(context.database)
  let segment = dummy.new_segment(context.database)

  let body =
    json.object([
      #("segment", json.string(uuid.to_string(segment.id))),
    ])

  let endpoint = "/api/startup/" <> uuid.to_string(startup.id) <> "/segment"
  let response =
    simulate.browser_request(http.Post, endpoint)
    |> simulate.json_body(body)
    |> dummy.with_startup_session(context, startup)
    |> web.handle_request(context)

  assert response.status == 201
  expect_json(response)

  let body = simulate.read_body(response)
  let assert Ok(returned) = json.parse(body, segment.decoder())
  assert returned.id == segment.id

  Nil
}

pub fn assign_segment_to_startup_conflict_test() -> Nil {
  use context <- server_test.with_context()

  let startup = dummy.new_startup(context.database)
  let segment = dummy.new_segment(context.database)

  // assigning once
  let assert Ok(_) =
    startup.assign_segment(context.database, startup.id, segment.id)

  let body =
    json.object([
      #("segment", json.string(uuid.to_string(segment.id))),
    ])

  // assigning twice
  let endpoint = "/api/startup/" <> uuid.to_string(startup.id) <> "/segment"
  let response =
    simulate.browser_request(http.Post, endpoint)
    |> simulate.json_body(body)
    |> dummy.with_startup_session(context, startup)
    |> web.handle_request(context)

  assert response.status == 409

  Nil
}

pub fn assign_technology_to_startup_test() -> Nil {
  use context <- server_test.with_context()

  let startup = dummy.new_startup(context.database)
  let techology = dummy.new_technology(context.database)

  let body =
    json.object([
      #("technology", json.string(uuid.to_string(techology.id))),
    ])

  let endpoint = "/api/startup/" <> uuid.to_string(startup.id) <> "/technology"
  let response =
    simulate.browser_request(http.Post, endpoint)
    |> simulate.json_body(body)
    |> dummy.with_startup_session(context, startup)
    |> web.handle_request(context)

  assert response.status == 201
  expect_json(response)

  let body = simulate.read_body(response)
  let assert Ok(returned) = json.parse(body, technology.decoder())
  assert returned.id == techology.id

  Nil
}

pub fn assign_technology_to_startup_conflict_test() -> Nil {
  use context <- server_test.with_context()

  let startup = dummy.new_startup(context.database)
  let technology = dummy.new_technology(context.database)

  // assigning once
  let assert Ok(_) =
    startup.assign_technology(context.database, startup.id, technology.id)

  let body =
    json.object([
      #("technology", json.string(uuid.to_string(technology.id))),
    ])

  // assigning twice
  let endpoint = "/api/startup/" <> uuid.to_string(startup.id) <> "/technology"
  let response =
    simulate.browser_request(http.Post, endpoint)
    |> simulate.json_body(body)
    |> dummy.with_startup_session(context, startup)
    |> web.handle_request(context)

  assert response.status == 409

  Nil
}

pub fn assign_expertise_to_startup_test() -> Nil {
  use context <- server_test.with_context()

  let startup = dummy.new_startup(context.database)
  let expertise = dummy.new_expertise(context.database)

  let body =
    json.object([
      #("expertise", json.string(uuid.to_string(expertise.id))),
    ])

  let endpoint = "/api/startup/" <> uuid.to_string(startup.id) <> "/expertise"
  let response =
    simulate.browser_request(http.Post, endpoint)
    |> simulate.json_body(body)
    |> dummy.with_startup_session(context, startup)
    |> web.handle_request(context)

  assert response.status == 201
  expect_json(response)

  let body = simulate.read_body(response)
  let assert Ok(returned) = json.parse(body, expertise.decoder())
  assert returned == expertise

  Nil
}

pub fn assign_expertise__to_startup_conflict_test() -> Nil {
  use context <- server_test.with_context()

  let startup = dummy.new_startup(context.database)
  let expertise = dummy.new_expertise(context.database)

  // assigning once
  let assert Ok(_) =
    startup.assign_expertise(context.database, startup.id, expertise.id)

  let body =
    json.object([
      #("expertise", json.string(uuid.to_string(expertise.id))),
    ])

  // assigning twice
  let endpoint = "/api/startup/" <> uuid.to_string(startup.id) <> "/expertise"
  let response =
    simulate.browser_request(http.Post, endpoint)
    |> simulate.json_body(body)
    |> dummy.with_startup_session(context, startup)
    |> web.handle_request(context)

  assert response.status == 409

  Nil
}

pub fn assign_service_to_startup_test() -> Nil {
  use context <- server_test.with_context()

  let startup = dummy.new_startup(context.database)
  let service = dummy.new_service(context.database)

  let body =
    json.object([
      #("service", json.string(uuid.to_string(service.id))),
    ])

  let endpoint = "/api/startup/" <> uuid.to_string(startup.id) <> "/service"
  let response =
    simulate.browser_request(http.Post, endpoint)
    |> simulate.json_body(body)
    |> dummy.with_startup_session(context, startup)
    |> web.handle_request(context)

  assert response.status == 201
  expect_json(response)

  let body = simulate.read_body(response)
  let assert Ok(returned) = json.parse(body, service.decoder())
  assert returned.id == service.id

  Nil
}

pub fn assign_service_to_startup__conflict_test() -> Nil {
  use context <- server_test.with_context()

  let startup = dummy.new_startup(context.database)
  let service = dummy.new_service(context.database)

  // assigning once
  let assert Ok(_) =
    startup.assign_service(context.database, startup.id, service.id)

  let body =
    json.object([
      #("service", json.string(uuid.to_string(service.id))),
    ])

  // assigning twice
  let endpoint = "/api/startup/" <> uuid.to_string(startup.id) <> "/service"
  let response =
    simulate.browser_request(http.Post, endpoint)
    |> simulate.json_body(body)
    |> dummy.with_startup_session(context, startup)
    |> web.handle_request(context)

  assert response.status == 409

  Nil
}

pub fn unassign_segment_from_startup_test() -> Nil {
  use context <- server_test.with_context()

  let startup = dummy.new_startup(context.database)
  let segment = dummy.new_segment(context.database)

  let assert Ok(_) =
    startup.assign_segment(context.database, startup.id, assign: segment.id)

  let endpoint =
    "/api/startup/"
    <> uuid.to_string(startup.id)
    <> "/segment/"
    <> uuid.to_string(segment.id)

  let response =
    simulate.browser_request(http.Delete, endpoint)
    |> dummy.with_startup_session(context, startup)
    |> web.handle_request(context)

  assert response.status == 200
  expect_json(response)

  let body = simulate.read_body(response)
  let assert Ok(returned) = json.parse(body, segment.decoder())
  assert returned.id == segment.id

  // It should no longer be assigned
  let assert Ok([]) = startup.get_segments(context.database, startup.id)

  Nil
}

pub fn unassign_missing_segment_from_startup_test() -> Nil {
  use context <- server_test.with_context()

  let startup = dummy.new_startup(context.database)
  let missing_id = uuid.v7()

  let endpoint =
    "/api/startup/"
    <> uuid.to_string(startup.id)
    <> "/segment/"
    <> uuid.to_string(missing_id)

  let response =
    simulate.browser_request(http.Delete, endpoint)
    |> dummy.with_startup_session(context, startup)
    |> web.handle_request(context)

  assert response.status == 404

  Nil
}

pub fn unassign_segment_from_startup_invalid_startup_id_test() -> Nil {
  use context <- server_test.with_context()

  let startup = dummy.new_startup(context.database)
  let segment = dummy.new_segment(context.database)

  // invalid startup id
  let endpoint = "/api/startup/wibble/segment/" <> uuid.to_string(segment.id)

  let response =
    simulate.browser_request(http.Delete, endpoint)
    |> dummy.with_startup_session(context, startup)
    |> web.handle_request(context)

  assert response.status == 400

  // invalid segment id
  let endpoint =
    "/api/startup/" <> uuid.to_string(startup.id) <> "/segment/wibble"

  let response =
    simulate.browser_request(http.Delete, endpoint)
    |> dummy.with_startup_session(context, startup)
    |> web.handle_request(context)

  assert response.status == 400

  Nil
}

pub fn unassign_service_from_startup_test() -> Nil {
  use context <- server_test.with_context()

  let startup = dummy.new_startup(context.database)
  let service = dummy.new_service(context.database)

  let assert Ok(_) =
    startup.assign_service(context.database, startup.id, assign: service.id)

  let endpoint =
    "/api/startup/"
    <> uuid.to_string(startup.id)
    <> "/service/"
    <> uuid.to_string(service.id)

  let response =
    simulate.browser_request(http.Delete, endpoint)
    |> dummy.with_startup_session(context, startup)
    |> web.handle_request(context)

  assert response.status == 200
  expect_json(response)

  let body = simulate.read_body(response)
  let assert Ok(returned) = json.parse(body, service.decoder())

  assert returned.id == service.id
  let assert Ok([]) = startup.get_services(context.database, startup.id)

  Nil
}

pub fn unassign_missing_service_from_startup_test() -> Nil {
  use context <- server_test.with_context()

  let startup = dummy.new_startup(context.database)
  let missing_id = uuid.v7()

  let endpoint =
    "/api/startup/"
    <> uuid.to_string(startup.id)
    <> "/service/"
    <> uuid.to_string(missing_id)

  let response =
    simulate.browser_request(http.Delete, endpoint)
    |> dummy.with_startup_session(context, startup)
    |> web.handle_request(context)

  assert response.status == 404

  Nil
}

pub fn unassign_service_from_startup_invalid_startup_id_test() -> Nil {
  use context <- server_test.with_context()

  let startup = dummy.new_startup(context.database)
  let service = dummy.new_service(context.database)

  // invalid startup id
  let endpoint = "/api/startup/wibble/service/" <> uuid.to_string(service.id)

  let response =
    simulate.browser_request(http.Delete, endpoint)
    |> dummy.with_startup_session(context, startup)
    |> web.handle_request(context)

  assert response.status == 400

  // invalid service id
  let endpoint =
    "/api/startup/" <> uuid.to_string(startup.id) <> "/service/wibble"

  let response =
    simulate.browser_request(http.Delete, endpoint)
    |> dummy.with_startup_session(context, startup)
    |> web.handle_request(context)

  assert response.status == 400

  Nil
}

pub fn unassign_expertise_from_startup_test() -> Nil {
  use context <- server_test.with_context()

  let startup = dummy.new_startup(context.database)
  let expertise = dummy.new_expertise(context.database)

  let assert Ok(_) =
    startup.assign_expertise(context.database, startup.id, assign: expertise.id)

  let endpoint =
    "/api/startup/"
    <> uuid.to_string(startup.id)
    <> "/expertise/"
    <> uuid.to_string(expertise.id)

  let response =
    simulate.browser_request(http.Delete, endpoint)
    |> dummy.with_startup_session(context, startup)
    |> web.handle_request(context)

  assert response.status == 200
  expect_json(response)

  let body = simulate.read_body(response)
  let assert Ok(returned) = json.parse(body, expertise.decoder())

  assert returned.id == expertise.id
  let assert Ok([]) = startup.get_expertises(context.database, startup.id)

  Nil
}

pub fn unassign_missing_expertise_from_startup_test() -> Nil {
  use context <- server_test.with_context()

  let startup = dummy.new_startup(context.database)
  let missing_id = uuid.v7()

  let endpoint =
    "/api/startup/"
    <> uuid.to_string(startup.id)
    <> "/expertise/"
    <> uuid.to_string(missing_id)

  let response =
    simulate.browser_request(http.Delete, endpoint)
    |> dummy.with_startup_session(context, startup)
    |> web.handle_request(context)

  assert response.status == 404

  Nil
}

pub fn unassign_expertise_from_startup_invalid_startup_id_test() -> Nil {
  use context <- server_test.with_context()

  let startup = dummy.new_startup(context.database)
  let expertise = dummy.new_expertise(context.database)

  // invalid startup id
  let endpoint =
    "/api/startup/wibble/expertise/" <> uuid.to_string(expertise.id)

  let response =
    simulate.browser_request(http.Delete, endpoint)
    |> dummy.with_startup_session(context, startup)
    |> web.handle_request(context)

  assert response.status == 400

  // invalid expertise id
  let endpoint =
    "/api/startup/" <> uuid.to_string(startup.id) <> "/expertise/wibble"

  let response =
    simulate.browser_request(http.Delete, endpoint)
    |> dummy.with_startup_session(context, startup)
    |> web.handle_request(context)

  assert response.status == 400

  Nil
}

pub fn unassign_technology_from_startup_test() -> Nil {
  use context <- server_test.with_context()

  let startup = dummy.new_startup(context.database)
  let technology = dummy.new_technology(context.database)

  let assert Ok(_) =
    startup.assign_technology(
      context.database,
      startup.id,
      assign: technology.id,
    )

  let endpoint =
    "/api/startup/"
    <> uuid.to_string(startup.id)
    <> "/technology/"
    <> uuid.to_string(technology.id)

  let response =
    simulate.browser_request(http.Delete, endpoint)
    |> dummy.with_startup_session(context, startup)
    |> web.handle_request(context)

  assert response.status == 200
  expect_json(response)

  let body = simulate.read_body(response)
  let assert Ok(returned) = json.parse(body, technology.decoder())

  assert returned == technology
  let assert Ok([]) = startup.get_technologies(context.database, startup.id)

  Nil
}

pub fn unassign_missing_technology_from_startup_test() -> Nil {
  use context <- server_test.with_context()

  let startup = dummy.new_startup(context.database)
  let missing_id = uuid.v7()

  let endpoint =
    "/api/startup/"
    <> uuid.to_string(startup.id)
    <> "/technology/"
    <> uuid.to_string(missing_id)

  let response =
    simulate.browser_request(http.Delete, endpoint)
    |> dummy.with_startup_session(context, startup)
    |> web.handle_request(context)

  assert response.status == 404

  Nil
}

pub fn unassign_technology_from_startup_invalid_startup_id_test() -> Nil {
  use context <- server_test.with_context()

  let startup = dummy.new_startup(context.database)
  let technology = dummy.new_technology(context.database)

  // invalid startup id
  let endpoint =
    "/api/startup/wibble/technology/" <> uuid.to_string(technology.id)

  let response =
    simulate.browser_request(http.Delete, endpoint)
    |> web.handle_request(context)

  assert response.status == 400

  // invalid technology id
  let endpoint =
    "/api/startup/" <> uuid.to_string(startup.id) <> "/technology/wibble"

  let response =
    simulate.browser_request(http.Delete, endpoint)
    |> dummy.with_startup_session(context, startup)
    |> web.handle_request(context)

  assert response.status == 400

  Nil
}

pub fn get_many_segments_test() -> Nil {
  use context <- server_test.with_context()
  let max = 6

  let segments = dummy.many(max, fn() { dummy.new_segment(context.database) })

  let response =
    simulate.browser_request(http.Get, "/api/segment")
    |> request.set_query([#("limit", int.to_string(max)), #("offset", "0")])
    |> web.handle_request(context)

  assert response.status == 200
  expect_json(response)

  let body = simulate.read_body(response)
  let assert Ok(returned) = json.parse(body, decode.list(segment.decoder()))
  assert list.all(returned, fn(item) { list.contains(segments, item) })

  Nil
}

pub fn get_many_technologies_test() -> Nil {
  use context <- server_test.with_context()
  let max = 6

  let technologies =
    dummy.many(max, fn() { dummy.new_technology(context.database) })

  let response =
    simulate.browser_request(http.Get, "/api/technology")
    |> request.set_query([#("limit", int.to_string(max)), #("offset", "0")])
    |> web.handle_request(context)

  assert response.status == 200
  expect_json(response)

  let body = simulate.read_body(response)
  let assert Ok(returned) = json.parse(body, decode.list(technology.decoder()))
  assert list.all(returned, fn(item) { list.contains(technologies, item) })

  Nil
}

pub fn get_many_technologies_missing_query_test() -> Nil {
  use context <- server_test.with_context()

  let response =
    simulate.browser_request(http.Get, "/api/technology")
    |> web.handle_request(context)

  assert response.status == 400

  Nil
}

pub fn get_many_technologies_invalid_query_test() -> Nil {
  use context <- server_test.with_context()

  let response =
    simulate.browser_request(http.Get, "/api/technology")
    |> request.set_query([#("limit", "wibble"), #("offset", "0")])
    |> web.handle_request(context)

  assert response.status == 400

  Nil
}

pub fn get_many_expertises_test() -> Nil {
  use context <- server_test.with_context()
  let max = 6

  let expertises =
    dummy.many(max, fn() { dummy.new_expertise(context.database) })

  let response =
    simulate.browser_request(http.Get, "/api/expertise")
    |> request.set_query([#("limit", int.to_string(max)), #("offset", "0")])
    |> web.handle_request(context)

  assert response.status == 200
  expect_json(response)

  let body = simulate.read_body(response)
  let assert Ok(returned) = json.parse(body, decode.list(expertise.decoder()))
  assert list.all(returned, fn(item) { list.contains(expertises, item) })

  Nil
}

pub fn get_many_expertises_missing_query_test() -> Nil {
  use context <- server_test.with_context()

  let response =
    simulate.browser_request(http.Get, "/api/expertise")
    |> web.handle_request(context)

  assert response.status == 400

  Nil
}

pub fn get_many_expertises_invalid_query_test() -> Nil {
  use context <- server_test.with_context()

  let response =
    simulate.browser_request(http.Get, "/api/expertise")
    |> request.set_query([#("limit", "wibble"), #("offset", "0")])
    |> web.handle_request(context)

  assert response.status == 400

  Nil
}

pub fn get_many_services_test() -> Nil {
  use context <- server_test.with_context()
  let max = 6

  let services = dummy.many(max, fn() { dummy.new_service(context.database) })

  let response =
    simulate.browser_request(http.Get, "/api/service")
    |> request.set_query([#("limit", int.to_string(max)), #("offset", "0")])
    |> web.handle_request(context)

  assert response.status == 200
  expect_json(response)

  let body = simulate.read_body(response)
  let assert Ok(returned) = json.parse(body, decode.list(service.decoder()))
  assert list.all(returned, fn(item) { list.contains(services, item) })

  Nil
}

pub fn get_many_services_missing_query_test() -> Nil {
  use context <- server_test.with_context()

  let response =
    simulate.browser_request(http.Get, "/api/service")
    |> web.handle_request(context)

  assert response.status == 400

  Nil
}

pub fn get_many_services_invalid_query_test() -> Nil {
  use context <- server_test.with_context()

  let response =
    simulate.browser_request(http.Get, "/api/service")
    |> request.set_query([#("limit", "wibble"), #("offset", "0")])
    |> web.handle_request(context)

  assert response.status == 400

  Nil
}

pub fn get_technology_by_id_test() -> Nil {
  use context <- server_test.with_context()

  let technology = dummy.new_technology(context.database)
  let endpoint = "/api/technology/" <> uuid.to_string(technology.id)

  let response =
    simulate.browser_request(http.Get, endpoint)
    |> web.handle_request(context)

  assert response.status == 200
  expect_json(response)

  let body = simulate.read_body(response)
  let assert Ok(returned) = json.parse(body, technology.decoder())
  assert returned.id == technology.id

  Nil
}

pub fn get_missing_technology_by_id_test() -> Nil {
  use context <- server_test.with_context()

  let endpoint = "/api/technology/" <> uuid.v7_string()

  let response =
    simulate.browser_request(http.Get, endpoint)
    |> web.handle_request(context)

  assert response.status == 404

  Nil
}

pub fn get_technology_by_invalid_id_test() -> Nil {
  use context <- server_test.with_context()

  let response =
    simulate.browser_request(http.Get, "/api/technology/wibble")
    |> web.handle_request(context)

  assert response.status == 400

  Nil
}

pub fn get_expertise_by_id_test() -> Nil {
  use context <- server_test.with_context()

  let expertise = dummy.new_expertise(context.database)
  let endpoint = "/api/expertise/" <> uuid.to_string(expertise.id)

  let response =
    simulate.browser_request(http.Get, endpoint)
    |> web.handle_request(context)

  assert response.status == 200
  expect_json(response)

  let body = simulate.read_body(response)
  let assert Ok(returned) = json.parse(body, expertise.decoder())
  assert returned.id == expertise.id

  Nil
}

pub fn get_missing_expertise_by_id_test() -> Nil {
  use context <- server_test.with_context()

  let endpoint = "/api/expertise/" <> uuid.v7_string()

  let response =
    simulate.browser_request(http.Get, endpoint)
    |> web.handle_request(context)

  assert response.status == 404

  Nil
}

pub fn get_expertise_by_invalid_id_test() -> Nil {
  use context <- server_test.with_context()

  let response =
    simulate.browser_request(http.Get, "/api/expertise/wibble")
    |> web.handle_request(context)

  assert response.status == 400

  Nil
}

pub fn get_service_by_id_test() -> Nil {
  use context <- server_test.with_context()

  let service = dummy.new_service(context.database)
  let endpoint = "/api/service/" <> uuid.to_string(service.id)

  let response =
    simulate.browser_request(http.Get, endpoint)
    |> web.handle_request(context)

  assert response.status == 200
  expect_json(response)

  let body = simulate.read_body(response)
  let assert Ok(returned) = json.parse(body, service.decoder())
  assert returned.id == service.id

  Nil
}

pub fn get_missing_service_by_id_test() -> Nil {
  use context <- server_test.with_context()

  let endpoint = "/api/service/" <> uuid.v7_string()

  let response =
    simulate.browser_request(http.Get, endpoint)
    |> web.handle_request(context)

  assert response.status == 404

  Nil
}

pub fn get_service_by_invalid_id_test() -> Nil {
  use context <- server_test.with_context()

  let response =
    simulate.browser_request(http.Get, "/api/service/wibble")
    |> web.handle_request(context)

  assert response.status == 400

  Nil
}

pub fn register_company_test() -> Nil {
  use context <- server_test.with_context()

  let body =
    json.object([
      #("name", json.string("wibble")),
      #("size", company.size_to_json(company.Big)),
      #("email", json.string("wibble@email.com")),
      #("password", json.string("wibble")),
      #("cnpj", json.string("12345678901234")),
      #("city", json.string("Recife")),
      #("state", json.string("PE")),
      #("website", json.string("")),
    ])

  let response =
    simulate.browser_request(http.Post, "/api/company")
    |> simulate.json_body(body)
    |> web.handle_request(context)

  assert response.status == 201
  expect_json(response)

  let body = simulate.read_body(response)
  let assert Ok(_) = json.parse(body, company.decoder())

  Nil
}

pub fn register_company_email_conflict_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)
  let body =
    json.object([
      #("name", json.string("wibble")),
      #("size", company.size_to_json(company.Micro)),
      #("email", email.to_json(company.email)),
      #("password", json.string("wibble")),
      #("cnpj", json.string("00000000000000")),
      #("city", json.string("Recife")),
      #("state", json.string("PE")),
      #("website", json.string("")),
    ])

  let response =
    simulate.browser_request(http.Post, "/api/company")
    |> simulate.json_body(body)
    |> web.handle_request(context)

  assert response.status == 409

  Nil
}

pub fn register_company_cnpj_conflict_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)
  let body =
    json.object([
      #("name", json.string("wibble")),
      #("size", company.size_to_json(company.Micro)),
      #("email", json.string("wobble@email.com")),
      #("password", json.string("wibble")),
      #("cnpj", cnpj.to_json(company.cnpj)),
      #("city", json.string("Recife")),
      #("state", json.string("PE")),
      #("website", json.string("")),
    ])

  let response =
    simulate.browser_request(http.Post, "/api/company")
    |> simulate.json_body(body)
    |> web.handle_request(context)

  assert response.status == 409

  Nil
}

pub fn get_company_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)
  let endpoint = "/api/company/" <> uuid.to_string(company.id)

  let response =
    simulate.browser_request(http.Get, endpoint)
    |> web.handle_request(context)

  assert response.status == 200
  expect_json(response)

  let body = simulate.read_body(response)
  let assert Ok(returned) = json.parse(body, company.decoder())
  assert returned.id == company.id

  Nil
}

pub fn get_missing_company_test() -> Nil {
  use context <- server_test.with_context()

  let id = uuid.v7_string()
  let endpoint = "/api/company/" <> id

  let response =
    simulate.browser_request(http.Get, endpoint)
    |> web.handle_request(context)

  assert response.status == 404

  Nil
}

pub fn update_company_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)

  let new_name = "Updated Porto"
  let new_city = "Olinda"
  let new_state = "PE"
  let new_email = dummy.new_email()
  let new_cnpj = dummy.new_cnpj()
  let assert Ok(new_website) = uri.parse("https://updated.com")

  let body =
    json.object([
      #("name", json.string(new_name)),
      #("city", json.string(new_city)),
      #("state", json.string(new_state)),
      #("website", json.string(uri.to_string(new_website))),
      #("size", company.size_to_json(company.Big)),
      #("email", email.to_json(new_email)),
      #("cnpj", cnpj.to_json(new_cnpj)),
    ])

  let endpoint = "/api/company/" <> uuid.to_string(company.id)
  let response =
    simulate.browser_request(http.Patch, endpoint)
    |> simulate.json_body(body)
    |> dummy.with_company_session(context, company)
    |> web.handle_request(context)

  assert response.status == 200
  expect_json(response)

  let body = simulate.read_body(response)
  let assert Ok(returned) = json.parse(body, company.decoder())

  assert returned.id == company.id
  assert returned.name == new_name
  assert returned.city == new_city
  assert returned.state == new_state
  assert returned.website == new_website
  assert returned.size == company.Big
  assert returned.email == new_email
  assert returned.cnpj == new_cnpj
  assert returned.created_at == company.created_at
  assert returned.is_active == company.is_active

  Nil
}

pub fn update_company_partial_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)
  let new_name = "Updated Porto"

  let body = json.object([#("name", json.string(new_name))])

  let endpoint = "/api/company/" <> uuid.to_string(company.id)
  let response =
    simulate.browser_request(http.Patch, endpoint)
    |> simulate.json_body(body)
    |> dummy.with_company_session(context, company)
    |> web.handle_request(context)

  assert response.status == 200
  expect_json(response)

  let body = simulate.read_body(response)
  let assert Ok(returned) = json.parse(body, company.decoder())

  assert returned.id == company.id
  assert returned.name == new_name
  assert returned.email == company.email
  assert returned.size == company.size
  assert returned.city == company.city
  assert returned.state == company.state
  assert returned.website == company.website

  Nil
}

pub fn update_company_ignores_empty_strings_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)

  let body =
    json.object([
      #("name", json.string("")),
      #("city", json.string("")),
      #("state", json.string("")),
      #("website", json.string("")),
    ])

  let endpoint = "/api/company/" <> uuid.to_string(company.id)
  let response =
    simulate.browser_request(http.Patch, endpoint)
    |> simulate.json_body(body)
    |> dummy.with_company_session(context, company)
    |> web.handle_request(context)

  assert response.status == 200
  expect_json(response)

  let body = simulate.read_body(response)
  let assert Ok(returned) = json.parse(body, company.decoder())

  assert returned.id == company.id
  assert returned.name == company.name
  assert returned.city == company.city
  assert returned.state == company.state
  assert returned.website == company.website

  Nil
}

pub fn update_company_invalid_json_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)

  let endpoint = "/api/company/" <> uuid.to_string(company.id)
  let response =
    simulate.browser_request(http.Patch, endpoint)
    |> simulate.string_body("{not valid json")
    |> request.set_header("content-type", "application/json")
    |> dummy.with_company_session(context, company)
    |> web.handle_request(context)

  assert response.status == 400

  Nil
}

pub fn update_company_invalid_id_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)
  let response =
    simulate.browser_request(http.Patch, "/api/company/wibble")
    |> simulate.json_body(json.object([]))
    |> dummy.with_company_session(context, company)
    |> web.handle_request(context)

  assert response.status == 400

  Nil
}

pub fn update_missing_company_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)
  let endpoint = "/api/company/" <> uuid.v7_string()
  let response =
    simulate.browser_request(http.Patch, endpoint)
    |> simulate.json_body(json.object([]))
    |> dummy.with_company_session(context, company)
    |> web.handle_request(context)

  assert response.status == 403

  Nil
}

pub fn update_company_email_conflict_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)
  let other = dummy.new_company(context.database)

  let body = json.object([#("email", email.to_json(other.email))])

  let endpoint = "/api/company/" <> uuid.to_string(company.id)
  let response =
    simulate.browser_request(http.Patch, endpoint)
    |> simulate.json_body(body)
    |> dummy.with_company_session(context, company)
    |> web.handle_request(context)

  assert response.status == 409

  Nil
}

pub fn update_company_cnpj_conflict_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)
  let other = dummy.new_company(context.database)

  let body = json.object([#("cnpj", cnpj.to_json(other.cnpj))])

  let endpoint = "/api/company/" <> uuid.to_string(company.id)
  let response =
    simulate.browser_request(http.Patch, endpoint)
    |> simulate.json_body(body)
    |> dummy.with_company_session(context, company)
    |> web.handle_request(context)

  assert response.status == 409

  Nil
}

pub fn update_company_invalid_fields_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)
  let endpoint = "/api/company/" <> uuid.to_string(company.id)

  let invalid_bodies = [
    json.object([#("size", json.string("wibble"))]),
    json.object([#("email", json.string("not-an-email"))]),
    json.object([#("cnpj", json.string("123"))]),
  ]

  list.each(invalid_bodies, fn(body) {
    let response =
      simulate.browser_request(http.Patch, endpoint)
      |> simulate.json_body(body)
      |> dummy.with_company_session(context, company)
      |> web.handle_request(context)

    assert response.status == 400
  })

  Nil
}

pub fn logout_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)
  let response =
    simulate.browser_request(http.Post, "/api/auth/logout")
    |> dummy.with_company_session(context, company)
    |> web.handle_request(context)

  assert response.status == 204

  Nil
}

pub fn logout_missing_session_test() -> Nil {
  use context <- server_test.with_context()

  let response =
    simulate.browser_request(http.Post, "/api/auth/logout")
    |> web.handle_request(context)

  assert response.status == 401

  Nil
}

pub fn get_segment_by_id_test() -> Nil {
  use context <- server_test.with_context()

  let segment = dummy.new_segment(context.database)
  let endpoint = "/api/segment/" <> uuid.to_string(segment.id)

  let response =
    simulate.browser_request(http.Get, endpoint)
    |> web.handle_request(context)

  assert response.status == 200
  expect_json(response)

  let body = simulate.read_body(response)
  let assert Ok(returned) = json.parse(body, segment.decoder())
  assert returned.id == segment.id

  Nil
}

pub fn get_missing_segment_by_id_test() -> Nil {
  use context <- server_test.with_context()

  let missing_id = uuid.v7()
  let endpoint = "/api/segment/" <> uuid.to_string(missing_id)

  let response =
    simulate.browser_request(http.Get, endpoint)
    |> web.handle_request(context)

  assert response.status == 404

  Nil
}

pub fn register_demand_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)
  let segment = dummy.new_segment(context.database)
  let service = dummy.new_service(context.database)
  let expertise = dummy.new_expertise(context.database)
  let technology = dummy.new_technology(context.database)

  let body =
    json.object([
      #("title", json.string("wibble")),
      #("description", json.string("description")),
      #("status", demand.status_to_json(demand.Open)),
      #("budget", json.float(3000.0)),
      #("segments", json.array([segment.id], internal.uuid_to_json)),
      #("services", json.array([service.id], internal.uuid_to_json)),
      #("expertises", json.array([expertise.id], internal.uuid_to_json)),
      #("technologies", json.array([technology.id], internal.uuid_to_json)),
    ])

  let endpoint = "/api/company/" <> uuid.to_string(company.id) <> "/demand"
  let response =
    simulate.browser_request(http.Post, endpoint)
    |> simulate.json_body(body)
    |> dummy.with_company_session(context, company)
    |> web.handle_request(context)

  assert response.status == 201
  expect_json(response)

  let body = simulate.read_body(response)
  let assert Ok(demand) =
    json.parse(body, decode.at(["demand"], demand.decoder()))

  // segments
  let assert Ok(assigned_segments) =
    demand.get_segments(context.database, demand.id)
  assert assigned_segments == [segment]

  // expertises
  let assert Ok(assigned_expertises) =
    demand.get_expertises(context.database, demand.id)
  assert assigned_expertises == [expertise]

  // services
  let assert Ok(assigned_services) =
    demand.get_services(context.database, demand.id)
  assert assigned_services == [service]

  // technologies
  let assert Ok(assigned_technologies) =
    demand.get_technologies(context.database, demand.id)
  assert assigned_technologies == [technology]

  Nil
}

pub fn register_demand_missing_budget_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)

  let body =
    json.object([
      #("title", json.string("wibble")),
      #("description", json.string("description")),
      #("status", demand.status_to_json(demand.Open)),
      // #("budget", json.null()),
      #("segments", json.array([], internal.uuid_to_json)),
      #("services", json.array([], internal.uuid_to_json)),
      #("expertises", json.array([], internal.uuid_to_json)),
      #("technologies", json.array([], internal.uuid_to_json)),
    ])

  let endpoint = "/api/company/" <> uuid.to_string(company.id) <> "/demand"
  let response =
    simulate.browser_request(http.Post, endpoint)
    |> simulate.json_body(body)
    |> dummy.with_company_session(context, company)
    |> web.handle_request(context)

  assert response.status == 201
  expect_json(response)

  let body = simulate.read_body(response)
  let assert Ok(demand) =
    json.parse(body, decode.at(["demand"], demand.decoder()))

  assert demand.budget == None

  Nil
}

pub fn register_demand_without_assignments_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)

  let body =
    json.object([
      #("title", json.string("wibble")),
      #("description", json.string("description")),
      #("status", demand.status_to_json(demand.Closed)),
      #("budget", json.float(2200.5)),
      #("segments", json.array([], internal.uuid_to_json)),
      #("services", json.array([], internal.uuid_to_json)),
      #("expertises", json.array([], internal.uuid_to_json)),
      #("technologies", json.array([], internal.uuid_to_json)),
    ])

  let endpoint = "/api/company/" <> uuid.to_string(company.id) <> "/demand"
  let response =
    simulate.browser_request(http.Post, endpoint)
    |> simulate.json_body(body)
    |> dummy.with_company_session(context, company)
    |> web.handle_request(context)

  assert response.status == 201
  expect_json(response)

  let body = simulate.read_body(response)
  let assert Ok(demand) =
    json.parse(body, decode.at(["demand"], demand.decoder()))

  assert demand.status == demand.Closed

  Nil
}

pub fn register_demand_invalid_company_id_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)

  let body =
    json.object([
      #("title", json.string("wibble")),
      #("description", json.string("description")),
      #("status", demand.status_to_json(demand.Closed)),
      #("budget", json.float(00.0)),
      #("segments", json.array([], internal.uuid_to_json)),
      #("services", json.array([], internal.uuid_to_json)),
      #("expertises", json.array([], internal.uuid_to_json)),
      #("technologies", json.array([], internal.uuid_to_json)),
    ])

  let response =
    simulate.browser_request(http.Post, "/api/company/wibble/demand")
    |> simulate.json_body(body)
    |> dummy.with_company_session(context, company)
    |> web.handle_request(context)

  assert response.status == 400

  Nil
}

pub fn register_demand_invalid_json_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)

  let endpoint = "/api/company/" <> uuid.to_string(company.id) <> "/demand"
  let response =
    simulate.browser_request(http.Post, endpoint)
    |> simulate.string_body("{not valid json")
    |> request.set_header("content-type", "application/json")
    |> dummy.with_company_session(context, company)
    |> web.handle_request(context)

  assert response.status == 400

  Nil
}

pub fn register_demand_missing_company_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)

  let body =
    json.object([
      #("title", json.string("wibble")),
      #("description", json.string("description")),
      #("status", demand.status_to_json(demand.Closed)),
      #("budget", json.float(00.0)),
      #("segments", json.array([], internal.uuid_to_json)),
      #("services", json.array([], internal.uuid_to_json)),
      #("expertises", json.array([], internal.uuid_to_json)),
      #("technologies", json.array([], internal.uuid_to_json)),
    ])

  let endpoint = "/api/company/" <> uuid.v7_string() <> "/demand"
  let response =
    simulate.browser_request(http.Post, endpoint)
    |> simulate.json_body(body)
    |> dummy.with_company_session(context, company)
    |> web.handle_request(context)

  assert response.status == 403

  Nil
}

pub fn register_demand_duplicate_assignment_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)
  let segment = dummy.new_segment(context.database)

  let body =
    json.object([
      #("title", json.string("wibble")),
      #("description", json.string("description")),
      #("status", demand.status_to_json(demand.Closed)),
      #("segments", json.array([segment.id, segment.id], internal.uuid_to_json)),
      #("budget", json.float(00.0)),
      #("services", json.array([], internal.uuid_to_json)),
      #("expertises", json.array([], internal.uuid_to_json)),
      #("technologies", json.array([], internal.uuid_to_json)),
    ])

  let endpoint = "/api/company/" <> uuid.to_string(company.id) <> "/demand"
  let response =
    simulate.browser_request(http.Post, endpoint)
    |> simulate.json_body(body)
    |> dummy.with_company_session(context, company)
    |> web.handle_request(context)

  assert response.status == 409

  Nil
}

pub fn get_demand_segments_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)
  let demand = dummy.new_demand(context.database, from: company.id)

  let segment_a = dummy.new_segment(context.database)
  let assert Ok(_) =
    demand.assign_segment(context.database, demand.id, assign: segment_a.id)

  let segment_b = dummy.new_segment(context.database)
  let assert Ok(_) =
    demand.assign_segment(context.database, demand.id, assign: segment_b.id)

  let endpoint =
    "/api/company/demand/" <> uuid.to_string(demand.id) <> "/segment"

  let response =
    simulate.browser_request(http.Get, endpoint)
    |> web.handle_request(context)

  assert response.status == 200
  expect_json(response)

  let body = simulate.read_body(response)
  let assert Ok(returned) = json.parse(body, decode.list(segment.decoder()))
  assert returned == [segment_a, segment_b]

  Nil
}

pub fn get_demand_services_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)
  let demand = dummy.new_demand(context.database, from: company.id)

  let service_a = dummy.new_service(context.database)
  let assert Ok(_) =
    demand.assign_service(context.database, demand.id, assign: service_a.id)

  let service_b = dummy.new_service(context.database)
  let assert Ok(_) =
    demand.assign_service(context.database, demand.id, assign: service_b.id)

  let endpoint =
    "/api/company/demand/" <> uuid.to_string(demand.id) <> "/service"
  let response =
    simulate.browser_request(http.Get, endpoint)
    |> web.handle_request(context)

  assert response.status == 200
  expect_json(response)

  let body = simulate.read_body(response)
  let assert Ok(returned) = json.parse(body, decode.list(service.decoder()))
  assert returned == [service_a, service_b]

  Nil
}

pub fn get_demand_technologies_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)
  let demand = dummy.new_demand(context.database, from: company.id)

  let technology_a = dummy.new_technology(context.database)
  let assert Ok(_) =
    demand.assign_technology(
      context.database,
      demand.id,
      assign: technology_a.id,
    )

  let technology_b = dummy.new_technology(context.database)
  let assert Ok(_) =
    demand.assign_technology(
      context.database,
      demand.id,
      assign: technology_b.id,
    )

  let endpoint =
    "/api/company/demand/" <> uuid.to_string(demand.id) <> "/technology"
  let response =
    simulate.browser_request(http.Get, endpoint)
    |> web.handle_request(context)

  assert response.status == 200
  expect_json(response)

  let body = simulate.read_body(response)
  let assert Ok(returned) = json.parse(body, decode.list(technology.decoder()))
  assert returned == [technology_a, technology_b]

  Nil
}

pub fn get_demand_expertises_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)
  let demand = dummy.new_demand(context.database, from: company.id)

  let expertise_a = dummy.new_expertise(context.database)
  let assert Ok(_) =
    demand.assign_expertise(context.database, demand.id, assign: expertise_a.id)

  let expertise_b = dummy.new_expertise(context.database)
  let assert Ok(_) =
    demand.assign_expertise(context.database, demand.id, assign: expertise_b.id)

  let endpoint =
    "/api/company/demand/" <> uuid.to_string(demand.id) <> "/expertise"
  let response =
    simulate.browser_request(http.Get, endpoint)
    |> web.handle_request(context)

  assert response.status == 200
  expect_json(response)

  let body = simulate.read_body(response)
  let assert Ok(returned) = json.parse(body, decode.list(expertise.decoder()))
  assert returned == [expertise_a, expertise_b]

  Nil
}

pub fn get_demand_segments_invalid_id_test() -> Nil {
  use context <- server_test.with_context()

  let response =
    simulate.browser_request(http.Get, "/api/company/demand/wibble/segment")
    |> web.handle_request(context)

  assert response.status == 400

  Nil
}

pub fn assign_segment_to_demand_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)
  let demand = dummy.new_demand(context.database, from: company.id)
  let segment = dummy.new_segment(context.database)

  let body =
    json.object([#("segment", json.string(uuid.to_string(segment.id)))])

  let endpoint =
    "/api/company/demand/" <> uuid.to_string(demand.id) <> "/segment"
  let response =
    simulate.browser_request(http.Post, endpoint)
    |> simulate.json_body(body)
    |> dummy.with_company_session(context, company)
    |> web.handle_request(context)

  assert response.status == 201
  expect_json(response)

  let body = simulate.read_body(response)
  let assert Ok(returned) = json.parse(body, segment.decoder())
  assert returned.id == segment.id

  Nil
}

pub fn assign_segment_to_demand_conflict_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)
  let demand = dummy.new_demand(context.database, from: company.id)
  let segment = dummy.new_segment(context.database)

  // assign once
  let assert Ok(_) =
    demand.assign_segment(context.database, demand.id, assign: segment.id)

  let body =
    json.object([#("segment", json.string(uuid.to_string(segment.id)))])

  // assign twice
  let endpoint =
    "/api/company/demand/" <> uuid.to_string(demand.id) <> "/segment"
  let response =
    simulate.browser_request(http.Post, endpoint)
    |> simulate.json_body(body)
    |> dummy.with_company_session(context, company)
    |> web.handle_request(context)

  assert response.status == 409

  Nil
}

pub fn unassign_segment_from_demand_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)
  let record = dummy.new_demand(context.database, from: company.id)
  let segment = dummy.new_segment(context.database)

  let assert Ok(_) =
    demand.assign_segment(context.database, record.id, assign: segment.id)

  let endpoint =
    "/api/company/demand/"
    <> uuid.to_string(record.id)
    <> "/segment/"
    <> uuid.to_string(segment.id)

  let response =
    simulate.browser_request(http.Delete, endpoint)
    |> dummy.with_company_session(context, company)
    |> web.handle_request(context)

  assert response.status == 200
  expect_json(response)

  let body = simulate.read_body(response)
  let assert Ok(returned) = json.parse(body, segment.decoder())
  assert returned == segment

  let assert Ok([]) = demand.get_segments(context.database, from: record.id)

  Nil
}

pub fn unassign_missing_segment_from_demand_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)
  let record = dummy.new_demand(context.database, from: company.id)
  let missing_id = uuid.v7()

  let endpoint =
    "/api/company/demand/"
    <> uuid.to_string(record.id)
    <> "/segment/"
    <> uuid.to_string(missing_id)

  let response =
    simulate.browser_request(http.Delete, endpoint)
    |> dummy.with_company_session(context, company)
    |> web.handle_request(context)

  assert response.status == 404

  Nil
}

pub fn assign_service_to_demand_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)
  let demand = dummy.new_demand(context.database, from: company.id)
  let service = dummy.new_service(context.database)

  let body =
    json.object([#("service", json.string(uuid.to_string(service.id)))])

  let endpoint =
    "/api/company/demand/" <> uuid.to_string(demand.id) <> "/service"
  let response =
    simulate.browser_request(http.Post, endpoint)
    |> simulate.json_body(body)
    |> dummy.with_company_session(context, company)
    |> web.handle_request(context)

  assert response.status == 201
  expect_json(response)

  let body = simulate.read_body(response)
  let assert Ok(returned) = json.parse(body, service.decoder())
  assert returned.id == service.id

  Nil
}

pub fn assign_service_to_demand_conflict_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)
  let demand = dummy.new_demand(context.database, from: company.id)
  let service = dummy.new_service(context.database)

  let assert Ok(_) =
    demand.assign_service(context.database, demand.id, assign: service.id)

  let body =
    json.object([#("service", json.string(uuid.to_string(service.id)))])

  let endpoint =
    "/api/company/demand/" <> uuid.to_string(demand.id) <> "/service"
  let response =
    simulate.browser_request(http.Post, endpoint)
    |> simulate.json_body(body)
    |> dummy.with_company_session(context, company)
    |> web.handle_request(context)

  assert response.status == 409

  Nil
}

pub fn unassign_demand_from_service_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)
  let record = dummy.new_demand(context.database, from: company.id)
  let service = dummy.new_service(context.database)

  let assert Ok(_) =
    demand.assign_service(context.database, record.id, assign: service.id)

  let endpoint =
    "/api/company/demand/"
    <> uuid.to_string(record.id)
    <> "/service/"
    <> uuid.to_string(service.id)

  let response =
    simulate.browser_request(http.Delete, endpoint)
    |> dummy.with_company_session(context, company)
    |> web.handle_request(context)

  assert response.status == 200
  expect_json(response)

  let body = simulate.read_body(response)
  let assert Ok(returned) = json.parse(body, service.decoder())
  assert returned.id == service.id

  let assert Ok([]) = demand.get_services(context.database, record.id)

  Nil
}

pub fn unassign_missing_service_from_demand_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)
  let demand = dummy.new_demand(context.database, from: company.id)
  let missing_id = uuid.v7()

  let endpoint =
    "/api/company/demand/"
    <> uuid.to_string(demand.id)
    <> "/service/"
    <> uuid.to_string(missing_id)

  let response =
    simulate.browser_request(http.Delete, endpoint)
    |> dummy.with_company_session(context, company)
    |> web.handle_request(context)

  assert response.status == 404

  Nil
}

pub fn assign_technology_to_demand_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)
  let demand = dummy.new_demand(context.database, from: company.id)
  let technology = dummy.new_technology(context.database)

  let body =
    json.object([#("technology", json.string(uuid.to_string(technology.id)))])

  let endpoint =
    "/api/company/demand/" <> uuid.to_string(demand.id) <> "/technology"
  let response =
    simulate.browser_request(http.Post, endpoint)
    |> simulate.json_body(body)
    |> dummy.with_company_session(context, company)
    |> web.handle_request(context)

  assert response.status == 201
  expect_json(response)

  let body = simulate.read_body(response)
  let assert Ok(returned) = json.parse(body, technology.decoder())
  assert returned.id == technology.id

  Nil
}

pub fn assign_technology_to_demand_conflict_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)
  let demand = dummy.new_demand(context.database, from: company.id)
  let technology = dummy.new_technology(context.database)

  let assert Ok(_) =
    demand.assign_technology(context.database, demand.id, assign: technology.id)

  let body =
    json.object([#("technology", json.string(uuid.to_string(technology.id)))])

  let endpoint =
    "/api/company/demand/" <> uuid.to_string(demand.id) <> "/technology"
  let response =
    simulate.browser_request(http.Post, endpoint)
    |> simulate.json_body(body)
    |> dummy.with_company_session(context, company)
    |> web.handle_request(context)

  assert response.status == 409

  Nil
}

pub fn unassign_demand_from_technology_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)
  let record = dummy.new_demand(context.database, from: company.id)
  let technology = dummy.new_technology(context.database)

  let assert Ok(_) =
    demand.assign_technology(context.database, record.id, assign: technology.id)

  let endpoint =
    "/api/company/demand/"
    <> uuid.to_string(record.id)
    <> "/technology/"
    <> uuid.to_string(technology.id)

  let response =
    simulate.browser_request(http.Delete, endpoint)
    |> dummy.with_company_session(context, company)
    |> web.handle_request(context)

  assert response.status == 200
  expect_json(response)

  let body = simulate.read_body(response)
  let assert Ok(returned) = json.parse(body, technology.decoder())
  assert returned.id == technology.id

  let assert Ok([]) = demand.get_technologies(context.database, record.id)

  Nil
}

pub fn unassign_missing_technology_from_demand_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)
  let demand = dummy.new_demand(context.database, from: company.id)
  let missing_id = uuid.v7()

  let endpoint =
    "/api/company/demand/"
    <> uuid.to_string(demand.id)
    <> "/technology/"
    <> uuid.to_string(missing_id)

  let response =
    simulate.browser_request(http.Delete, endpoint)
    |> dummy.with_company_session(context, company)
    |> web.handle_request(context)

  assert response.status == 404

  Nil
}

pub fn assign_expertise_to_demand_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)
  let demand = dummy.new_demand(context.database, from: company.id)
  let expertise = dummy.new_expertise(context.database)

  let body =
    json.object([#("expertise", json.string(uuid.to_string(expertise.id)))])

  let endpoint =
    "/api/company/demand/" <> uuid.to_string(demand.id) <> "/expertise"

  let response =
    simulate.browser_request(http.Post, endpoint)
    |> simulate.json_body(body)
    |> dummy.with_company_session(context, company)
    |> web.handle_request(context)

  assert response.status == 201
  expect_json(response)

  let body = simulate.read_body(response)
  let assert Ok(returned) = json.parse(body, expertise.decoder())
  assert returned.id == expertise.id

  Nil
}

pub fn assign_expertise_to_demand_conflict_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)
  let demand = dummy.new_demand(context.database, from: company.id)
  let expertise = dummy.new_expertise(context.database)

  let assert Ok(_) =
    demand.assign_expertise(context.database, demand.id, assign: expertise.id)

  let body =
    json.object([#("expertise", json.string(uuid.to_string(expertise.id)))])

  let endpoint =
    "/api/company/demand/" <> uuid.to_string(demand.id) <> "/expertise"

  let response =
    simulate.browser_request(http.Post, endpoint)
    |> simulate.json_body(body)
    |> dummy.with_company_session(context, company)
    |> web.handle_request(context)

  assert response.status == 409

  Nil
}

pub fn unassign_demand_from_expertise_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)
  let demand = dummy.new_demand(context.database, from: company.id)
  let expertise = dummy.new_expertise(context.database)

  let assert Ok(_) =
    demand.assign_expertise(context.database, demand.id, assign: expertise.id)

  let endpoint =
    "/api/company/demand/"
    <> uuid.to_string(demand.id)
    <> "/expertise/"
    <> uuid.to_string(expertise.id)

  let response =
    simulate.browser_request(http.Delete, endpoint)
    |> dummy.with_company_session(context, company)
    |> web.handle_request(context)

  assert response.status == 200
  expect_json(response)

  let body = simulate.read_body(response)
  let assert Ok(returned) = json.parse(body, expertise.decoder())
  assert returned.id == expertise.id

  let assert Ok([]) = demand.get_expertises(context.database, demand.id)

  Nil
}

pub fn unassign_missing_expertise_from_demand_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)
  let demand = dummy.new_demand(context.database, from: company.id)
  let missing_id = uuid.v7()

  let endpoint =
    "/api/company/demand/"
    <> uuid.to_string(demand.id)
    <> "/expertise/"
    <> uuid.to_string(missing_id)

  let response =
    simulate.browser_request(http.Delete, endpoint)
    |> dummy.with_company_session(context, company)
    |> web.handle_request(context)

  assert response.status == 404

  Nil
}

pub fn assign_segment_to_missing_demand_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)
  let segment = dummy.new_segment(context.database)
  let body =
    json.object([#("segment", json.string(uuid.to_string(segment.id)))])

  let endpoint = "/api/company/demand/" <> uuid.v7_string() <> "/segment"
  let response =
    simulate.browser_request(http.Post, endpoint)
    |> simulate.json_body(body)
    |> dummy.with_company_session(context, company)
    |> web.handle_request(context)

  assert response.status == 404

  Nil
}

pub fn assign_missing_segment_to_demand_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)
  let demand = dummy.new_demand(context.database, from: company.id)

  let body = json.object([#("segment", json.string(uuid.v7_string()))])

  let endpoint =
    "/api/company/demand/" <> uuid.to_string(demand.id) <> "/segment"
  let response =
    simulate.browser_request(http.Post, endpoint)
    |> simulate.json_body(body)
    |> dummy.with_company_session(context, company)
    |> web.handle_request(context)

  assert response.status == 404

  Nil
}

pub fn assign_segment_to_demand_invalid_demand_id_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)
  let segment = dummy.new_segment(context.database)
  let body =
    json.object([#("segment", json.string(uuid.to_string(segment.id)))])

  let response =
    simulate.browser_request(http.Post, "/api/company/demand/wibble/segment")
    |> simulate.json_body(body)
    |> dummy.with_company_session(context, company)
    |> web.handle_request(context)

  assert response.status == 400

  Nil
}

pub fn delete_demand_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)
  let demand = dummy.new_demand(context.database, company.id)

  let endpoint = "/api/company/demand/" <> uuid.to_string(demand.id)
  let response =
    simulate.browser_request(http.Delete, endpoint)
    |> dummy.with_company_session(context, company)
    |> web.handle_request(context)

  assert response.status == 200
  expect_json(response)

  let body = simulate.read_body(response)
  let assert Ok(returned) = json.parse(body, demand.decoder())

  assert returned.id == demand.id

  Nil
}

pub fn delete_missing_demand_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)

  let endpoint = "/api/company/demand/" <> uuid.v7_string()
  let response =
    simulate.browser_request(http.Delete, endpoint)
    |> dummy.with_company_session(context, company)
    |> web.handle_request(context)

  assert response.status == 404

  Nil
}

pub fn update_demand_as_owner_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)
  let demand = dummy.new_demand(context.database, from: company.id)

  let body =
    json.object([
      #("title", json.string("updated title")),
      #("description", json.string("updated description")),
    ])

  let endpoint = "/api/company/demand/" <> uuid.to_string(demand.id)
  let response =
    simulate.browser_request(http.Patch, endpoint)
    |> simulate.json_body(body)
    |> dummy.with_company_session(context, company)
    |> web.handle_request(context)

  assert response.status == 200
  expect_json(response)

  let body = simulate.read_body(response)
  let assert Ok(returned) = json.parse(body, demand.decoder())

  assert returned.id == demand.id
  assert returned.title == "updated title"
  assert returned.description == "updated description"

  let assert Ok(persisted) = demand.get(context.database, demand.id)
  assert persisted.title == "updated title"
  assert persisted.description == "updated description"

  Nil
}

pub fn update_demand_as_admin_test() -> Nil {
  use context <- server_test.with_context()

  let admin = dummy.new_admin(context.database)
  let company = dummy.new_company(context.database)
  let demand = dummy.new_demand(context.database, from: company.id)

  let body =
    json.object([
      #("title", json.string("updated title")),
      #("description", json.string("updated description")),
    ])

  let endpoint = "/api/company/demand/" <> uuid.to_string(demand.id)
  let response =
    simulate.browser_request(http.Patch, endpoint)
    |> simulate.json_body(body)
    |> dummy.with_admin_session(context, admin)
    |> web.handle_request(context)

  assert response.status == 200
  expect_json(response)

  let body = simulate.read_body(response)
  let assert Ok(returned) = json.parse(body, demand.decoder())

  assert returned.id == demand.id
  assert returned.title == "updated title"
  assert returned.description == "updated description"

  let assert Ok(persisted) = demand.get(context.database, demand.id)
  assert persisted.title == "updated title"
  assert persisted.description == "updated description"

  Nil
}

pub fn update_demand_partial_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)
  let demand = dummy.new_demand(context.database, from: company.id)

  let body =
    json.object([
      #("title", json.string("updated title")),
    ])

  let endpoint = "/api/company/demand/" <> uuid.to_string(demand.id)
  let response =
    simulate.browser_request(http.Patch, endpoint)
    |> simulate.json_body(body)
    |> dummy.with_company_session(context, company)
    |> web.handle_request(context)

  assert response.status == 200
  expect_json(response)

  let body = simulate.read_body(response)
  let assert Ok(returned) = json.parse(body, demand.decoder())

  assert returned.title == "updated title"
  assert returned.description == demand.description

  let assert Ok(persisted) = demand.get(context.database, demand.id)
  assert persisted.title == "updated title"
  assert persisted.description == demand.description

  Nil
}

pub fn update_demand_ignores_empty_fields_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)
  let demand = dummy.new_demand(context.database, from: company.id)

  let body =
    json.object([
      #("title", json.string("")),
      #("description", json.string("")),
    ])

  let endpoint = "/api/company/demand/" <> uuid.to_string(demand.id)
  let response =
    simulate.browser_request(http.Patch, endpoint)
    |> simulate.json_body(body)
    |> dummy.with_company_session(context, company)
    |> web.handle_request(context)

  assert response.status == 200
  expect_json(response)

  let body = simulate.read_body(response)
  let assert Ok(returned) = json.parse(body, demand.decoder())

  assert returned.title == demand.title
  assert returned.description == demand.description

  let assert Ok(persisted) = demand.get(context.database, demand.id)
  assert persisted.title == demand.title
  assert persisted.description == demand.description

  Nil
}

pub fn update_demand_invalid_json_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)
  let record = dummy.new_demand(context.database, from: company.id)

  let endpoint = "/api/company/demand/" <> uuid.to_string(record.id)
  let response =
    simulate.browser_request(http.Patch, endpoint)
    |> simulate.string_body("{not valid json")
    |> request.set_header("content-type", "application/json")
    |> dummy.with_company_session(context, company)
    |> web.handle_request(context)

  assert response.status == 400

  Nil
}

pub fn update_demand_invalid_id_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)

  let body =
    json.object([
      #("title", json.string("updated title")),
    ])

  let response =
    simulate.browser_request(http.Patch, "/api/company/demand/wibble")
    |> simulate.json_body(body)
    |> dummy.with_company_session(context, company)
    |> web.handle_request(context)

  assert response.status == 400

  Nil
}

pub fn update_missing_demand_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)

  let body =
    json.object([
      #("title", json.string("updated title")),
    ])

  let endpoint = "/api/company/demand/" <> uuid.v7_string()
  let response =
    simulate.browser_request(http.Patch, endpoint)
    |> simulate.json_body(body)
    |> dummy.with_company_session(context, company)
    |> web.handle_request(context)

  assert response.status == 404

  Nil
}

pub fn update_demand_requires_demand_owner_test() -> Nil {
  use context <- server_test.with_context()

  let owner = dummy.new_company(context.database)
  let other = dummy.new_company(context.database)
  let startup = dummy.new_startup(context.database)
  let record = dummy.new_demand(context.database, from: owner.id)

  let body =
    json.object([
      #("title", json.string("updated title")),
    ])

  let endpoint = "/api/company/demand/" <> uuid.to_string(record.id)

  // no session
  let response =
    simulate.browser_request(http.Patch, endpoint)
    |> simulate.json_body(body)
    |> web.handle_request(context)
  assert response.status == 401

  // startup session
  let response =
    simulate.browser_request(http.Patch, endpoint)
    |> simulate.json_body(body)
    |> dummy.with_startup_session(context, startup)
    |> web.handle_request(context)
  assert response.status == 403

  // a different company's session
  let response =
    simulate.browser_request(http.Patch, endpoint)
    |> simulate.json_body(body)
    |> dummy.with_company_session(context, other)
    |> web.handle_request(context)
  assert response.status == 403

  let assert Ok(persisted) = demand.get(context.database, record.id)
  assert persisted.title == record.title

  Nil
}

pub fn update_demand_budget_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)
  let demand = dummy.new_demand(context.database, from: company.id)

  let body = json.object([#("budget", json.float(27_000.0))])

  let endpoint =
    "/api/company/demand/" <> uuid.to_string(demand.id) <> "/budget"
  let response =
    simulate.browser_request(http.Patch, endpoint)
    |> simulate.json_body(body)
    |> dummy.with_company_session(context, company)
    |> web.handle_request(context)

  assert response.status == 200
  expect_json(response)

  let body = simulate.read_body(response)
  let assert Ok(returned) = json.parse(body, demand.decoder())

  assert returned.id == demand.id
  assert returned.budget == Some(27_000.0)

  Nil
}

pub fn update_demand_budget_zero_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)
  let demand = dummy.new_demand(context.database, from: company.id)
  let assert Ok(_) = demand.update_budget(context.database, demand.id, 27_000.0)

  // a zero budget removes the demand's budget
  let body = json.object([#("budget", json.float(0.0))])

  let endpoint =
    "/api/company/demand/" <> uuid.to_string(demand.id) <> "/budget"
  let response =
    simulate.browser_request(http.Patch, endpoint)
    |> simulate.json_body(body)
    |> dummy.with_company_session(context, company)
    |> web.handle_request(context)

  assert response.status == 200
  expect_json(response)

  let body = simulate.read_body(response)
  let assert Ok(returned) = json.parse(body, demand.decoder())

  assert returned.budget == None

  Nil
}

pub fn update_demand_budget_invalid_json_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)
  let demand = dummy.new_demand(context.database, from: company.id)

  let endpoint =
    "/api/company/demand/" <> uuid.to_string(demand.id) <> "/budget"
  let response =
    simulate.browser_request(http.Patch, endpoint)
    |> simulate.string_body("{not valid json")
    |> request.set_header("content-type", "application/json")
    |> dummy.with_company_session(context, company)
    |> web.handle_request(context)

  assert response.status == 400

  Nil
}

pub fn update_demand_budget_invalid_body_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)
  let demand = dummy.new_demand(context.database, from: company.id)

  let endpoint =
    "/api/company/demand/" <> uuid.to_string(demand.id) <> "/budget"

  let invalid_bodies = [
    // missing budget
    json.object([]),
    // negative budget
    json.object([#("budget", json.float(-1.0))]),
  ]

  list.each(invalid_bodies, fn(body) {
    let response =
      simulate.browser_request(http.Patch, endpoint)
      |> simulate.json_body(body)
      |> dummy.with_company_session(context, company)
      |> web.handle_request(context)

    assert response.status == 400
  })

  Nil
}

pub fn update_demand_budget_invalid_id_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)
  let body = json.object([#("budget", json.float(27_000.0))])

  let response =
    simulate.browser_request(http.Patch, "/api/company/demand/wibble/budget")
    |> simulate.json_body(body)
    |> dummy.with_company_session(context, company)
    |> web.handle_request(context)

  assert response.status == 400

  Nil
}

pub fn update_missing_demand_budget_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)
  let body = json.object([#("budget", json.float(27_000.0))])

  let endpoint = "/api/company/demand/" <> uuid.v7_string() <> "/budget"
  let response =
    simulate.browser_request(http.Patch, endpoint)
    |> simulate.json_body(body)
    |> dummy.with_company_session(context, company)
    |> web.handle_request(context)

  assert response.status == 404

  Nil
}

pub fn update_demand_budget_requires_demand_owner_test() -> Nil {
  use context <- server_test.with_context()

  let owner_company = dummy.new_company(context.database)
  let other_company = dummy.new_company(context.database)

  let startup = dummy.new_startup(context.database)
  let demand = dummy.new_demand(context.database, from: owner_company.id)

  let body = json.object([#("budget", json.float(27_000.0))])

  let endpoint =
    "/api/company/demand/" <> uuid.to_string(demand.id) <> "/budget"

  // no session
  let response =
    simulate.browser_request(http.Patch, endpoint)
    |> simulate.json_body(body)
    |> web.handle_request(context)
  assert response.status == 401

  // startup session
  let response =
    simulate.browser_request(http.Patch, endpoint)
    |> simulate.json_body(body)
    |> dummy.with_startup_session(context, startup)
    |> web.handle_request(context)
  assert response.status == 403

  // a different company's session
  let response =
    simulate.browser_request(http.Patch, endpoint)
    |> simulate.json_body(body)
    |> dummy.with_company_session(context, other_company)
    |> web.handle_request(context)
  assert response.status == 403

  Nil
}

pub fn remove_demand_budget_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)
  let demand = dummy.new_demand(context.database, from: company.id)
  let assert Ok(_) = demand.update_budget(context.database, demand.id, 27_000.0)

  let endpoint =
    "/api/company/demand/" <> uuid.to_string(demand.id) <> "/budget"
  let response =
    simulate.browser_request(http.Delete, endpoint)
    |> dummy.with_company_session(context, company)
    |> web.handle_request(context)

  assert response.status == 200
  expect_json(response)

  let body = simulate.read_body(response)
  let assert Ok(returned) = json.parse(body, demand.decoder())

  assert returned.id == demand.id
  assert returned.budget == None

  Nil
}

pub fn remove_demand_budget_without_budget_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)
  let demand = dummy.new_demand(context.database, from: company.id)

  let endpoint =
    "/api/company/demand/" <> uuid.to_string(demand.id) <> "/budget"
  let response =
    simulate.browser_request(http.Delete, endpoint)
    |> dummy.with_company_session(context, company)
    |> web.handle_request(context)

  assert response.status == 200
  expect_json(response)

  let body = simulate.read_body(response)
  let assert Ok(returned) = json.parse(body, demand.decoder())

  assert returned.id == demand.id
  assert returned.budget == None

  Nil
}

pub fn remove_demand_budget_invalid_id_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)

  let response =
    simulate.browser_request(http.Delete, "/api/company/demand/wibble/budget")
    |> dummy.with_company_session(context, company)
    |> web.handle_request(context)

  assert response.status == 400

  Nil
}

pub fn remove_missing_demand_budget_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)

  let endpoint = "/api/company/demand/" <> uuid.v7_string() <> "/budget"
  let response =
    simulate.browser_request(http.Delete, endpoint)
    |> dummy.with_company_session(context, company)
    |> web.handle_request(context)

  assert response.status == 404

  Nil
}

pub fn remove_demand_budget_requires_demand_owner_test() -> Nil {
  use context <- server_test.with_context()

  let owner_company = dummy.new_company(context.database)
  let other_company = dummy.new_company(context.database)

  let startup = dummy.new_startup(context.database)
  let demand = dummy.new_demand(context.database, from: owner_company.id)
  let assert Ok(_) = demand.update_budget(context.database, demand.id, 27_000.0)

  let endpoint =
    "/api/company/demand/" <> uuid.to_string(demand.id) <> "/budget"

  // no session
  let response =
    simulate.browser_request(http.Delete, endpoint)
    |> web.handle_request(context)
  assert response.status == 401

  // startup session
  let response =
    simulate.browser_request(http.Delete, endpoint)
    |> dummy.with_startup_session(context, startup)
    |> web.handle_request(context)
  assert response.status == 403

  // a different company's session
  let response =
    simulate.browser_request(http.Delete, endpoint)
    |> dummy.with_company_session(context, other_company)
    |> web.handle_request(context)
  assert response.status == 403

  Nil
}

pub fn get_startup_lgpd_consent_test() -> Nil {
  use context <- server_test.with_context()

  let startup = dummy.new_startup(context.database)

  let version = 1
  let assert Ok(version_one) =
    lgpd.grant_consent(
      context.database,
      for: lgpd.Startup(startup.id),
      version:,
    )

  let version = 2
  let assert Ok(_) =
    lgpd.register_new_policy(
      context.database,
      version,
      "http://localhost/",
      "wibble",
    )

  let assert Ok(version_two) =
    lgpd.revoke_consent(
      context.database,
      from: lgpd.Startup(startup.id),
      version:,
    )

  let endpoint = "/api/startup/" <> uuid.to_string(startup.id) <> "/lgpd"
  let response =
    simulate.browser_request(http.Get, endpoint)
    |> web.handle_request(context)

  assert response.status == 200
  expect_json(response)

  let body = simulate.read_body(response)

  let assert Ok(returned) =
    json.parse(body, decode.list(lgpd.consent_decoder()))

  assert returned == [version_one, version_two]

  Nil
}

pub fn get_startup_lgpd_consent_missing_test() -> Nil {
  use context <- server_test.with_context()

  // Startup exists, but has no consent records.
  let startup = dummy.new_startup(context.database)
  let endpoint = "/api/startup/" <> uuid.to_string(startup.id) <> "/lgpd"

  let response =
    simulate.browser_request(http.Get, endpoint)
    |> web.handle_request(context)

  assert response.status == 200
  expect_json(response)

  let body = simulate.read_body(response)
  let assert Ok([]) = json.parse(body, decode.list(lgpd.consent_decoder()))

  Nil
}

pub fn get_startup_lgpd_consent_invalid_id_test() -> Nil {
  use context <- server_test.with_context()

  let response =
    simulate.browser_request(http.Get, "/api/startup/wibble/lgpd")
    |> web.handle_request(context)

  assert response.status == 400

  Nil
}

pub fn get_company_lgpd_consent_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)

  let assert Ok(version_one) =
    lgpd.grant_consent(
      context.database,
      for: lgpd.Company(company.id),
      version: 1,
    )

  let version = 2
  let assert Ok(_) =
    lgpd.register_new_policy(
      context.database,
      version,
      "http://localhost/",
      "wibble",
    )

  let assert Ok(version_two) =
    lgpd.revoke_consent(
      context.database,
      from: lgpd.Company(company.id),
      version:,
    )

  let endpoint = "/api/company/" <> uuid.to_string(company.id) <> "/lgpd"
  let response =
    simulate.browser_request(http.Get, endpoint)
    |> web.handle_request(context)

  assert response.status == 200
  expect_json(response)

  let body = simulate.read_body(response)

  let assert Ok(returned) =
    json.parse(body, decode.list(lgpd.consent_decoder()))

  assert returned == [version_one, version_two]

  Nil
}

pub fn get_company_lgpd_consent_missing_test() -> Nil {
  use context <- server_test.with_context()

  // Company exists, but has no consent records.
  let company = dummy.new_company(context.database)
  let endpoint = "/api/company/" <> uuid.to_string(company.id) <> "/lgpd"

  let response =
    simulate.browser_request(http.Get, endpoint)
    |> web.handle_request(context)

  assert response.status == 200
  expect_json(response)

  let body = simulate.read_body(response)
  let assert Ok([]) = json.parse(body, decode.list(lgpd.consent_decoder()))

  Nil
}

pub fn get_company_lgpd_consent_invalid_id_test() -> Nil {
  use context <- server_test.with_context()

  let response =
    simulate.browser_request(http.Get, "/api/company/wibble/lgpd")
    |> web.handle_request(context)

  assert response.status == 400

  Nil
}

pub fn grant_startup_lgpd_consent_test() -> Nil {
  use context <- server_test.with_context()

  let startup = dummy.new_startup(context.database)
  let version = 1

  let endpoint =
    "/api/startup/"
    <> uuid.to_string(startup.id)
    <> "/lgpd/"
    <> int.to_string(version)

  let response =
    simulate.browser_request(http.Post, endpoint)
    |> dummy.with_startup_session(context, startup)
    |> web.handle_request(context)

  assert response.status == 200
  expect_json(response)

  let body = simulate.read_body(response)
  let assert Ok(returned) = json.parse(body, lgpd.consent_decoder())

  assert returned
    == lgpd.Granted(
      subject: lgpd.Startup(startup.id),
      updated_at: returned.updated_at,
      version: version,
    )

  Nil
}

pub fn revoke_startup_lgpd_consent_test() -> Nil {
  use context <- server_test.with_context()

  let startup = dummy.new_startup(context.database)
  let version = 1

  let endpoint =
    "/api/startup/"
    <> uuid.to_string(startup.id)
    <> "/lgpd/"
    <> int.to_string(version)

  let response =
    simulate.browser_request(http.Delete, endpoint)
    |> dummy.with_startup_session(context, startup)
    |> web.handle_request(context)

  assert response.status == 200
  expect_json(response)

  let body = simulate.read_body(response)
  let assert Ok(returned) = json.parse(body, lgpd.consent_decoder())

  assert returned
    == lgpd.Revoked(
      subject: lgpd.Startup(startup.id),
      updated_at: returned.updated_at,
      version: version,
    )

  Nil
}

pub fn grant_startup_lgpd_consent_with_company_session_test() -> Nil {
  use context <- server_test.with_context()

  let startup = dummy.new_startup(context.database)
  let company = dummy.new_company(context.database)
  let version = 1

  let endpoint =
    "/api/startup/"
    <> uuid.to_string(startup.id)
    <> "/lgpd/"
    <> int.to_string(version)

  let response =
    simulate.browser_request(http.Post, endpoint)
    |> dummy.with_company_session(context, company)
    |> web.handle_request(context)

  assert response.status == 403

  Nil
}

pub fn grant_startup_lgpd_consent_with_other_startup_session_test() -> Nil {
  use context <- server_test.with_context()

  let startup = dummy.new_startup(context.database)
  let other = dummy.new_startup(context.database)
  let version = 1

  let endpoint =
    "/api/startup/"
    <> uuid.to_string(startup.id)
    <> "/lgpd/"
    <> int.to_string(version)

  let response =
    simulate.browser_request(http.Post, endpoint)
    |> dummy.with_startup_session(context, other)
    |> web.handle_request(context)

  assert response.status == 403

  Nil
}

pub fn revoke_startup_lgpd_consent_with_company_session_test() -> Nil {
  use context <- server_test.with_context()

  let startup = dummy.new_startup(context.database)
  let company = dummy.new_company(context.database)
  let version = 1

  let endpoint =
    "/api/startup/"
    <> uuid.to_string(startup.id)
    <> "/lgpd/"
    <> int.to_string(version)

  let response =
    simulate.browser_request(http.Delete, endpoint)
    |> dummy.with_company_session(context, company)
    |> web.handle_request(context)

  assert response.status == 403

  Nil
}

pub fn revoke_startup_lgpd_consent_with_other_startup_session_test() -> Nil {
  use context <- server_test.with_context()

  let startup = dummy.new_startup(context.database)
  let other = dummy.new_startup(context.database)
  let version = 1

  let endpoint =
    "/api/startup/"
    <> uuid.to_string(startup.id)
    <> "/lgpd/"
    <> int.to_string(version)

  let response =
    simulate.browser_request(http.Delete, endpoint)
    |> dummy.with_startup_session(context, other)
    |> web.handle_request(context)

  assert response.status == 403

  Nil
}

pub fn grant_company_lgpd_consent_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)
  let version = 1

  let endpoint =
    "/api/company/"
    <> uuid.to_string(company.id)
    <> "/lgpd/"
    <> int.to_string(version)

  let response =
    simulate.browser_request(http.Post, endpoint)
    |> dummy.with_company_session(context, company)
    |> web.handle_request(context)

  assert response.status == 200
  expect_json(response)

  let body = simulate.read_body(response)
  let assert Ok(returned) = json.parse(body, lgpd.consent_decoder())

  assert returned
    == lgpd.Granted(
      subject: lgpd.Company(company.id),
      updated_at: returned.updated_at,
      version: version,
    )

  Nil
}

pub fn revoke_company_lgpd_consent_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)
  let version = 1

  let endpoint =
    "/api/company/"
    <> uuid.to_string(company.id)
    <> "/lgpd/"
    <> int.to_string(version)

  let response =
    simulate.browser_request(http.Delete, endpoint)
    |> dummy.with_company_session(context, company)
    |> web.handle_request(context)

  assert response.status == 200
  expect_json(response)

  let body = simulate.read_body(response)
  let assert Ok(returned) = json.parse(body, lgpd.consent_decoder())

  assert returned
    == lgpd.Revoked(
      subject: lgpd.Company(company.id),
      updated_at: returned.updated_at,
      version: version,
    )

  Nil
}

pub fn grant_lgpd_consent_missing_startup_test() -> Nil {
  use context <- server_test.with_context()

  let missing_id = uuid.v7()
  let endpoint = "/api/startup/" <> uuid.to_string(missing_id) <> "/lgpd/1"
  let startup = dummy.new_startup(context.database)
  let missing =
    startup.Startup(..startup, id: missing_id, email: dummy.new_email())
  let response =
    simulate.browser_request(http.Post, endpoint)
    |> dummy.with_startup_session(context, missing)
    |> web.handle_request(context)

  assert response.status == 401

  Nil
}

pub fn grant_lgpd_consent_missing_company_test() -> Nil {
  use context <- server_test.with_context()

  let missing_id = uuid.v7()
  let endpoint = "/api/company/" <> uuid.to_string(missing_id) <> "/lgpd/1"
  let company = dummy.new_company(context.database)
  let missing =
    company.Company(..company, id: missing_id, email: dummy.new_email())
  let response =
    simulate.browser_request(http.Post, endpoint)
    |> dummy.with_company_session(context, missing)
    |> web.handle_request(context)

  assert response.status == 401

  Nil
}

pub fn grant_lgpd_consent_invalid_startup_id_test() -> Nil {
  use context <- server_test.with_context()

  // Invalid Startup ID
  let response =
    simulate.browser_request(http.Post, "/api/startup/wibble/lgpd/1")
    |> web.handle_request(context)

  assert response.status == 400

  // Invalid Company ID
  let response =
    simulate.browser_request(http.Post, "/api/company/wibble/lgpd/1")
    |> web.handle_request(context)

  assert response.status == 400

  Nil
}

pub fn grant_lgpd_consent_invalid_version_test() -> Nil {
  use context <- server_test.with_context()

  let startup = dummy.new_startup(context.database)
  let company = dummy.new_company(context.database)

  let invalid_versions = ["wibble", "0", "-1"]

  list.each(invalid_versions, fn(version) {
    // Startup
    let endpoint =
      "/api/startup/" <> uuid.to_string(startup.id) <> "/lgpd/" <> version

    let response =
      simulate.browser_request(http.Post, endpoint)
      |> dummy.with_startup_session(context, startup)
      |> web.handle_request(context)

    assert response.status == 400

    // Company
    let endpoint =
      "/api/company/" <> uuid.to_string(company.id) <> "/lgpd/" <> version

    let response =
      simulate.browser_request(http.Post, endpoint)
      |> dummy.with_company_session(context, company)
      |> web.handle_request(context)

    assert response.status == 400
  })

  Nil
}

pub fn revoke_startup_lgpd_consent_invalid_startup_id_test() -> Nil {
  use context <- server_test.with_context()

  let response =
    simulate.browser_request(http.Delete, "/api/startup/wibble/lgpd/1")
    |> web.handle_request(context)

  assert response.status == 400

  let response =
    simulate.browser_request(http.Delete, "/api/company/wibble/lgpd/1")
    |> web.handle_request(context)

  assert response.status == 400

  Nil
}

pub fn revoke_startup_lgpd_consent_invalid_version_test() -> Nil {
  use context <- server_test.with_context()

  let startup = dummy.new_startup(context.database)
  let endpoint = "/api/startup/" <> uuid.to_string(startup.id) <> "/lgpd/wibble"

  let response =
    simulate.browser_request(http.Delete, endpoint)
    |> dummy.with_startup_session(context, startup)
    |> web.handle_request(context)

  assert response.status == 400

  Nil
}

pub fn request_connection_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)
  let startup = dummy.new_startup(context.database)

  let body = json.object([#("startup", internal.uuid_to_json(startup.id))])
  let endpoint = "/api/company/" <> uuid.to_string(company.id) <> "/connection"

  let response =
    simulate.browser_request(http.Post, endpoint)
    |> simulate.json_body(body)
    |> dummy.with_company_session(context, company)
    |> web.handle_request(context)

  assert response.status == 201
  expect_json(response)

  let body = simulate.read_body(response)
  let assert Ok(returned) = json.parse(body, connection.decoder())

  assert returned
    == connection.Connection(
      company: company.id,
      startup: startup.id,
      status: connection.Pending,
      created_at: returned.created_at,
      updated_at: returned.updated_at,
    )

  Nil
}

pub fn request_connection_conflict_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)
  let startup = dummy.new_startup(context.database)

  // request the connection once
  let assert Ok(_) =
    company.request_connection(context.database, company.id, to: startup.id)

  // requesting again should conflict
  let body = json.object([#("startup", internal.uuid_to_json(startup.id))])
  let endpoint = "/api/company/" <> uuid.to_string(company.id) <> "/connection"

  let response =
    simulate.browser_request(http.Post, endpoint)
    |> simulate.json_body(body)
    |> dummy.with_company_session(context, company)
    |> web.handle_request(context)

  assert response.status == 409

  Nil
}

pub fn request_connection_missing_startup_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)
  let missing_id = uuid.v7()

  let body = json.object([#("startup", internal.uuid_to_json(missing_id))])
  let endpoint = "/api/company/" <> uuid.to_string(company.id) <> "/connection"

  let response =
    simulate.browser_request(http.Post, endpoint)
    |> simulate.json_body(body)
    |> dummy.with_company_session(context, company)
    |> web.handle_request(context)

  assert response.status == 404

  Nil
}

pub fn request_connection_invalid_startup_id_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)
  let body = json.object([#("startup", json.string("wibble"))])
  let endpoint = "/api/company/" <> uuid.to_string(company.id) <> "/connection"

  let response =
    simulate.browser_request(http.Post, endpoint)
    |> simulate.json_body(body)
    |> dummy.with_company_session(context, company)
    |> web.handle_request(context)

  assert response.status == 400

  Nil
}

pub fn request_connection_invalid_json_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)
  let endpoint = "/api/company/" <> uuid.to_string(company.id) <> "/connection"

  let response =
    simulate.browser_request(http.Post, endpoint)
    |> simulate.string_body("{not valid json")
    |> request.set_header("content-type", "application/json")
    |> dummy.with_company_session(context, company)
    |> web.handle_request(context)

  assert response.status == 400

  Nil
}

pub fn request_connection_requires_matching_company_session_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)
  let other = dummy.new_company(context.database)
  let startup = dummy.new_startup(context.database)

  let body = json.object([#("startup", internal.uuid_to_json(startup.id))])
  let endpoint = "/api/company/" <> uuid.to_string(company.id) <> "/connection"

  // no session
  let response =
    simulate.browser_request(http.Post, endpoint)
    |> simulate.json_body(body)
    |> web.handle_request(context)
  assert response.status == 401

  // startup session
  let response =
    simulate.browser_request(http.Post, endpoint)
    |> simulate.json_body(body)
    |> dummy.with_startup_session(context, startup)
    |> web.handle_request(context)
  assert response.status == 403

  // a different company session
  let response =
    simulate.browser_request(http.Post, endpoint)
    |> simulate.json_body(body)
    |> dummy.with_company_session(context, other)
    |> web.handle_request(context)

  assert response.status == 403

  Nil
}

pub fn get_company_connections_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)
  let startup_a = dummy.new_startup(context.database)
  let startup_b = dummy.new_startup(context.database)

  let assert Ok(requested_a) =
    company.request_connection(context.database, company.id, to: startup_a.id)

  let assert Ok(requested_b) =
    company.request_connection(context.database, company.id, to: startup_b.id)

  let endpoint = "/api/company/" <> uuid.to_string(company.id) <> "/connection"
  let response =
    simulate.browser_request(http.Get, endpoint)
    |> request.set_query([#("limit", "100"), #("offset", "0")])
    |> web.handle_request(context)

  assert response.status == 200
  expect_json(response)

  let body = simulate.read_body(response)
  let assert Ok(returned) = json.parse(body, decode.list(connection.decoder()))

  assert set.from_list(returned) == set.from_list([requested_a, requested_b])

  Nil
}

pub fn get_company_connections_pagination_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)
  let startup_a = dummy.new_startup(context.database)
  let startup_b = dummy.new_startup(context.database)
  let startup_c = dummy.new_startup(context.database)

  let assert Ok(_) =
    company.request_connection(context.database, company.id, to: startup_a.id)

  let assert Ok(_) =
    company.request_connection(context.database, company.id, to: startup_b.id)

  let assert Ok(_) =
    company.request_connection(context.database, company.id, to: startup_c.id)

  let endpoint = "/api/company/" <> uuid.to_string(company.id) <> "/connection"

  // first page
  let response =
    simulate.browser_request(http.Get, endpoint)
    |> request.set_query([#("limit", "2"), #("offset", "0")])
    |> web.handle_request(context)

  assert response.status == 200
  let body = simulate.read_body(response)
  let assert Ok(page) = json.parse(body, decode.list(connection.decoder()))
  assert list.length(page) == 2

  // last page
  let response =
    simulate.browser_request(http.Get, endpoint)
    |> request.set_query([#("limit", "2"), #("offset", "2")])
    |> web.handle_request(context)

  assert response.status == 200
  let body = simulate.read_body(response)
  let assert Ok(page) = json.parse(body, decode.list(connection.decoder()))
  assert list.length(page) == 1

  // past the end
  let response =
    simulate.browser_request(http.Get, endpoint)
    |> request.set_query([#("limit", "2"), #("offset", "10")])
    |> web.handle_request(context)
  assert response.status == 200
  let body = simulate.read_body(response)
  let assert Ok([]) = json.parse(body, decode.list(connection.decoder()))

  Nil
}

pub fn get_company_connections_missing_query_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)
  let endpoint = "/api/company/" <> uuid.to_string(company.id) <> "/connection"

  let response =
    simulate.browser_request(http.Get, endpoint)
    |> web.handle_request(context)

  assert response.status == 400

  Nil
}

pub fn get_company_connections_invalid_query_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)
  let endpoint = "/api/company/" <> uuid.to_string(company.id) <> "/connection"

  let response =
    simulate.browser_request(http.Get, endpoint)
    |> request.set_query([#("limit", "wibble"), #("offset", "0")])
    |> web.handle_request(context)

  assert response.status == 400

  Nil
}

pub fn get_company_connections_invalid_id_test() -> Nil {
  use context <- server_test.with_context()

  let response =
    simulate.browser_request(http.Get, "/api/company/wibble/connection")
    |> request.set_query([#("limit", "10"), #("offset", "0")])
    |> web.handle_request(context)

  assert response.status == 400

  Nil
}

pub fn get_startup_connections_test() -> Nil {
  use context <- server_test.with_context()

  let company_a = dummy.new_company(context.database)
  let company_b = dummy.new_company(context.database)
  let startup = dummy.new_startup(context.database)

  let assert Ok(requested_a) =
    company.request_connection(context.database, company_a.id, to: startup.id)
  let assert Ok(requested_b) =
    company.request_connection(context.database, company_b.id, to: startup.id)

  let endpoint = "/api/startup/" <> uuid.to_string(startup.id) <> "/connection"
  let response =
    simulate.browser_request(http.Get, endpoint)
    |> request.set_query([#("limit", "100"), #("offset", "0")])
    |> web.handle_request(context)

  assert response.status == 200
  expect_json(response)

  let body = simulate.read_body(response)
  let assert Ok(returned) = json.parse(body, decode.list(connection.decoder()))

  assert set.from_list(returned) == set.from_list([requested_a, requested_b])

  Nil
}

pub fn get_startup_connections_missing_query_test() -> Nil {
  use context <- server_test.with_context()

  let startup = dummy.new_startup(context.database)
  let endpoint = "/api/startup/" <> uuid.to_string(startup.id) <> "/connection"

  let response =
    simulate.browser_request(http.Get, endpoint)
    |> web.handle_request(context)

  assert response.status == 400

  Nil
}

pub fn get_startup_connections_invalid_query_test() -> Nil {
  use context <- server_test.with_context()

  let startup = dummy.new_startup(context.database)
  let endpoint = "/api/startup/" <> uuid.to_string(startup.id) <> "/connection"

  let response =
    simulate.browser_request(http.Get, endpoint)
    |> request.set_query([#("limit", "wibble"), #("offset", "0")])
    |> web.handle_request(context)

  assert response.status == 400

  Nil
}

pub fn get_startup_connections_invalid_id_test() -> Nil {
  use context <- server_test.with_context()

  let response =
    simulate.browser_request(http.Get, "/api/startup/wibble/connection")
    |> request.set_query([#("limit", "10"), #("offset", "0")])
    |> web.handle_request(context)

  assert response.status == 400

  Nil
}

pub fn accept_connection_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)
  let startup = dummy.new_startup(context.database)

  let assert Ok(requested) =
    company.request_connection(context.database, company.id, to: startup.id)

  let body =
    json.object([
      #("status", connection.status_to_json(connection.Accepted)),
    ])

  let endpoint =
    "/api/startup/"
    <> uuid.to_string(startup.id)
    <> "/connection/"
    <> uuid.to_string(company.id)

  let response =
    simulate.browser_request(http.Patch, endpoint)
    |> simulate.json_body(body)
    |> dummy.with_startup_session(context, startup)
    |> web.handle_request(context)

  assert response.status == 200
  expect_json(response)

  let body = simulate.read_body(response)
  let assert Ok(returned) = json.parse(body, connection.decoder())

  assert returned
    == connection.Connection(
      company: company.id,
      startup: startup.id,
      status: connection.Accepted,
      created_at: requested.created_at,
      updated_at: returned.updated_at,
    )

  Nil
}

pub fn decline_connection_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)
  let startup = dummy.new_startup(context.database)

  let assert Ok(requested) =
    company.request_connection(context.database, company.id, to: startup.id)

  let body =
    json.object([
      #("status", connection.status_to_json(connection.Declined)),
    ])

  let endpoint =
    "/api/startup/"
    <> uuid.to_string(startup.id)
    <> "/connection/"
    <> uuid.to_string(company.id)

  let response =
    simulate.browser_request(http.Patch, endpoint)
    |> simulate.json_body(body)
    |> dummy.with_startup_session(context, startup)
    |> web.handle_request(context)

  assert response.status == 200
  expect_json(response)

  let body = simulate.read_body(response)
  let assert Ok(returned) = json.parse(body, connection.decoder())

  assert returned
    == connection.Connection(
      company: company.id,
      startup: startup.id,
      status: connection.Declined,
      created_at: requested.created_at,
      updated_at: returned.updated_at,
    )

  Nil
}

pub fn update_connection_non_pending_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)
  let startup = dummy.new_startup(context.database)

  let assert Ok(_) =
    company.request_connection(context.database, company.id, to: startup.id)

  // Accept the connection once
  let assert Ok(_) =
    startup.accept_connection(context.database, startup.id, from: company.id)

  // Accepting it again should fail because it is no longer pending
  let body =
    json.object([
      #("status", connection.status_to_json(connection.Accepted)),
    ])

  let endpoint =
    "/api/startup/"
    <> uuid.to_string(startup.id)
    <> "/connection/"
    <> uuid.to_string(company.id)

  let response =
    simulate.browser_request(http.Patch, endpoint)
    |> simulate.json_body(body)
    |> dummy.with_startup_session(context, startup)
    |> web.handle_request(context)

  assert response.status == 404

  Nil
}

pub fn update_connection_missing_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)
  let startup = dummy.new_startup(context.database)

  let body =
    json.object([
      #("status", connection.status_to_json(connection.Accepted)),
    ])

  let endpoint =
    "/api/startup/"
    <> uuid.to_string(startup.id)
    <> "/connection/"
    <> uuid.to_string(company.id)

  let response =
    simulate.browser_request(http.Patch, endpoint)
    |> simulate.json_body(body)
    |> dummy.with_startup_session(context, startup)
    |> web.handle_request(context)

  assert response.status == 404

  Nil
}

pub fn update_connection_pending_status_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)
  let startup = dummy.new_startup(context.database)

  let assert Ok(_) =
    company.request_connection(context.database, company.id, to: startup.id)

  let body =
    json.object([
      #("status", connection.status_to_json(connection.Pending)),
    ])

  let endpoint =
    "/api/startup/"
    <> uuid.to_string(startup.id)
    <> "/connection/"
    <> uuid.to_string(company.id)

  let response =
    simulate.browser_request(http.Patch, endpoint)
    |> simulate.json_body(body)
    |> dummy.with_startup_session(context, startup)
    |> web.handle_request(context)

  assert response.status == 400

  Nil
}

pub fn update_connection_invalid_status_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)
  let startup = dummy.new_startup(context.database)

  let body = json.object([#("status", json.string("wibble"))])
  let endpoint =
    "/api/startup/"
    <> uuid.to_string(startup.id)
    <> "/connection/"
    <> uuid.to_string(company.id)

  let response =
    simulate.browser_request(http.Patch, endpoint)
    |> simulate.json_body(body)
    |> dummy.with_startup_session(context, startup)
    |> web.handle_request(context)

  assert response.status == 400

  Nil
}

pub fn update_connection_invalid_id_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)
  let startup = dummy.new_startup(context.database)

  let body =
    json.object([
      #("status", connection.status_to_json(connection.Accepted)),
    ])

  // Invalid Startup ID
  let endpoint = "/api/startup/wibble/connection/" <> uuid.to_string(company.id)
  let response =
    simulate.browser_request(http.Patch, endpoint)
    |> simulate.json_body(body)
    |> dummy.with_startup_session(context, startup)
    |> web.handle_request(context)
  assert response.status == 400

  // Invalid Company ID
  let endpoint =
    "/api/startup/" <> uuid.to_string(startup.id) <> "/connection/wibble"
  let response =
    simulate.browser_request(http.Patch, endpoint)
    |> simulate.json_body(body)
    |> dummy.with_startup_session(context, startup)
    |> web.handle_request(context)
  assert response.status == 400

  Nil
}

pub fn update_connection_invalid_json_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)
  let startup = dummy.new_startup(context.database)

  let endpoint =
    "/api/startup/"
    <> uuid.to_string(startup.id)
    <> "/connection/"
    <> uuid.to_string(company.id)

  let response =
    simulate.browser_request(http.Patch, endpoint)
    |> simulate.string_body("{not valid json")
    |> request.set_header("content-type", "application/json")
    |> dummy.with_startup_session(context, startup)
    |> web.handle_request(context)

  assert response.status == 400

  Nil
}

pub fn update_connection_requires_matching_startup_session_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)
  let startup = dummy.new_startup(context.database)
  let other = dummy.new_startup(context.database)

  let body =
    json.object([
      #("status", connection.status_to_json(connection.Accepted)),
    ])

  let endpoint =
    "/api/startup/"
    <> uuid.to_string(startup.id)
    <> "/connection/"
    <> uuid.to_string(company.id)

  // no session
  let response =
    simulate.browser_request(http.Patch, endpoint)
    |> simulate.json_body(body)
    |> web.handle_request(context)
  assert response.status == 401

  // company session
  let response =
    simulate.browser_request(http.Patch, endpoint)
    |> simulate.json_body(body)
    |> dummy.with_company_session(context, company)
    |> web.handle_request(context)
  assert response.status == 403

  // a different startup session
  let response =
    simulate.browser_request(http.Patch, endpoint)
    |> simulate.json_body(body)
    |> dummy.with_startup_session(context, other)
    |> web.handle_request(context)
  assert response.status == 403

  Nil
}

pub fn delete_company_connection_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)
  let startup = dummy.new_startup(context.database)

  let assert Ok(requested) =
    company.request_connection(context.database, company.id, to: startup.id)

  let endpoint =
    "/api/company/"
    <> uuid.to_string(company.id)
    <> "/connection/"
    <> uuid.to_string(startup.id)

  let response =
    simulate.browser_request(http.Delete, endpoint)
    |> dummy.with_company_session(context, company)
    |> web.handle_request(context)

  assert response.status == 200
  expect_json(response)

  let body = simulate.read_body(response)
  let assert Ok(returned) = json.parse(body, connection.decoder())
  assert returned == requested

  // the connection is gone
  let assert Ok([]) =
    company.get_connections(context.database, company.id, limit: 100, offset: 0)

  Nil
}

pub fn delete_startup_connection_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)
  let startup = dummy.new_startup(context.database)

  let assert Ok(requested) =
    company.request_connection(context.database, company.id, to: startup.id)

  let endpoint =
    "/api/startup/"
    <> uuid.to_string(startup.id)
    <> "/connection/"
    <> uuid.to_string(company.id)

  let response =
    simulate.browser_request(http.Delete, endpoint)
    |> dummy.with_startup_session(context, startup)
    |> web.handle_request(context)

  assert response.status == 200
  expect_json(response)

  let body = simulate.read_body(response)
  let assert Ok(returned) = json.parse(body, connection.decoder())
  assert returned == requested

  // the connection is gone
  let assert Ok([]) =
    startup.get_connections(context.database, startup.id, limit: 100, offset: 0)

  Nil
}

pub fn delete_missing_connection_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)
  let startup = dummy.new_startup(context.database)

  // company side
  let endpoint =
    "/api/company/"
    <> uuid.to_string(company.id)
    <> "/connection/"
    <> uuid.v7_string()

  let response =
    simulate.browser_request(http.Delete, endpoint)
    |> dummy.with_company_session(context, company)
    |> web.handle_request(context)
  assert response.status == 404

  // startup side
  let endpoint =
    "/api/startup/"
    <> uuid.to_string(startup.id)
    <> "/connection/"
    <> uuid.v7_string()

  let response =
    simulate.browser_request(http.Delete, endpoint)
    |> dummy.with_startup_session(context, startup)
    |> web.handle_request(context)

  assert response.status == 404

  Nil
}

pub fn delete_connection_invalid_id_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)
  let startup = dummy.new_startup(context.database)

  // invalid company id
  let response =
    simulate.browser_request(
      http.Delete,
      "/api/company/wibble/connection/" <> uuid.to_string(startup.id),
    )
    |> dummy.with_company_session(context, company)
    |> web.handle_request(context)
  assert response.status == 400

  // invalid startup id on the company route
  let response =
    simulate.browser_request(
      http.Delete,
      "/api/company/" <> uuid.to_string(company.id) <> "/connection/wibble",
    )
    |> dummy.with_company_session(context, company)
    |> web.handle_request(context)
  assert response.status == 400

  // invalid startup id
  let response =
    simulate.browser_request(
      http.Delete,
      "/api/startup/wibble/connection/" <> uuid.to_string(company.id),
    )
    |> dummy.with_startup_session(context, startup)
    |> web.handle_request(context)
  assert response.status == 400

  // invalid company id on the startup route
  let response =
    simulate.browser_request(
      http.Delete,
      "/api/startup/" <> uuid.to_string(startup.id) <> "/connection/wibble",
    )
    |> dummy.with_startup_session(context, startup)
    |> web.handle_request(context)
  assert response.status == 400

  Nil
}

pub fn delete_connection_requires_matching_session_test() -> Nil {
  use context <- server_test.with_context()

  let company_a = dummy.new_company(context.database)
  let company_b = dummy.new_company(context.database)
  let startup_a = dummy.new_startup(context.database)
  let startup_b = dummy.new_startup(context.database)

  let assert Ok(_) =
    company.request_connection(context.database, company_a.id, to: startup_a.id)

  let company_endpoint =
    "/api/company/"
    <> uuid.to_string(company_a.id)
    <> "/connection/"
    <> uuid.to_string(startup_a.id)

  let startup_endpoint =
    "/api/startup/"
    <> uuid.to_string(startup_a.id)
    <> "/connection/"
    <> uuid.to_string(company_a.id)

  // no session
  let response =
    simulate.browser_request(http.Delete, company_endpoint)
    |> web.handle_request(context)
  assert response.status == 401

  // startup session on the company route
  let response =
    simulate.browser_request(http.Delete, company_endpoint)
    |> dummy.with_startup_session(context, startup_a)
    |> web.handle_request(context)
  assert response.status == 403

  // a different company session
  let response =
    simulate.browser_request(http.Delete, company_endpoint)
    |> dummy.with_company_session(context, company_b)
    |> web.handle_request(context)
  assert response.status == 403

  // company session on the startup route
  let response =
    simulate.browser_request(http.Delete, startup_endpoint)
    |> dummy.with_company_session(context, company_a)
    |> web.handle_request(context)
  assert response.status == 403

  // a different startup session
  let response =
    simulate.browser_request(http.Delete, startup_endpoint)
    |> dummy.with_startup_session(context, startup_b)
    |> web.handle_request(context)
  assert response.status == 403

  Nil
}

pub fn get_startup_canvas_empty_test() -> Nil {
  use context <- server_test.with_context()

  let startup = dummy.new_startup(context.database)
  let endpoint = "/api/startup/" <> uuid.to_string(startup.id) <> "/canvas"

  let response =
    simulate.browser_request(http.Get, endpoint)
    |> dummy.with_startup_session(context, startup)
    |> web.handle_request(context)

  assert response.status == 200
  expect_json(response)

  let body = simulate.read_body(response)
  let assert Ok(returned) = json.parse(body, startup.canvas_decoder())
  assert returned == startup.empty_canvas

  Nil
}

pub fn get_startup_canvas_test() -> Nil {
  use context <- server_test.with_context()

  let startup = dummy.new_startup(context.database)

  let canvas =
    startup.Canvas(
      customer_segments: "Pequenas e médias empresas",
      value_proposition: "Reduzir custos operacionais com automação",
      channels: "Site, vendas diretas e parceiros",
      customer_relationships: "Suporte dedicado e onboarding",
      revenue_streams: "Assinatura mensal e implantação",
      key_resources: "Equipe de engenharia e infraestrutura em nuvem",
      key_activities: "Desenvolvimento, suporte e vendas",
      key_partnerships: "Provedores de nuvem e consultorias",
      cost_structure: "Folha de pagamento, nuvem e marketing",
    )

  let assert Ok(_) = startup.upsert_canvas(context.database, startup.id, canvas)

  let endpoint = "/api/startup/" <> uuid.to_string(startup.id) <> "/canvas"
  let response =
    simulate.browser_request(http.Get, endpoint)
    |> dummy.with_startup_session(context, startup)
    |> web.handle_request(context)

  assert response.status == 200
  expect_json(response)

  let body = simulate.read_body(response)
  let assert Ok(returned) = json.parse(body, startup.canvas_decoder())
  assert returned == canvas

  Nil
}

pub fn get_startup_canvas_missing_session_test() -> Nil {
  use context <- server_test.with_context()

  let startup = dummy.new_startup(context.database)
  let endpoint = "/api/startup/" <> uuid.to_string(startup.id) <> "/canvas"

  let response =
    simulate.browser_request(http.Get, endpoint)
    |> web.handle_request(context)

  assert response.status == 401

  Nil
}

pub fn get_startup_canvas_invalid_id_test() -> Nil {
  use context <- server_test.with_context()

  let response =
    simulate.browser_request(http.Get, "/api/startup/wibble/canvas")
    |> web.handle_request(context)

  assert response.status == 400

  Nil
}

pub fn get_missing_startup_canvas_test() -> Nil {
  use context <- server_test.with_context()

  let startup = dummy.new_startup(context.database)
  let endpoint = "/api/startup/" <> uuid.v7_string() <> "/canvas"

  let response =
    simulate.browser_request(http.Get, endpoint)
    |> dummy.with_startup_session(context, startup)
    |> web.handle_request(context)

  assert response.status == 404

  Nil
}

pub fn upsert_startup_canvas_test() -> Nil {
  use context <- server_test.with_context()

  let startup = dummy.new_startup(context.database)

  let canvas =
    startup.Canvas(
      customer_segments: "Pequenas e médias empresas",
      value_proposition: "Reduzir custos operacionais com automação",
      channels: "Site, vendas diretas e parceiros",
      customer_relationships: "Suporte dedicado e onboarding",
      revenue_streams: "Assinatura mensal e implantação",
      key_resources: "Equipe de engenharia e infraestrutura em nuvem",
      key_activities: "Desenvolvimento, suporte e vendas",
      key_partnerships: "Provedores de nuvem e consultorias",
      cost_structure: "Folha de pagamento, nuvem e marketing",
    )

  let body =
    json.object([
      #("customer_segments", json.string(canvas.customer_segments)),
      #("value_proposition", json.string(canvas.value_proposition)),
      #("channels", json.string(canvas.channels)),
      #("customer_relationships", json.string(canvas.customer_relationships)),
      #("revenue_streams", json.string(canvas.revenue_streams)),
      #("key_resources", json.string(canvas.key_resources)),
      #("key_activities", json.string(canvas.key_activities)),
      #("key_partnerships", json.string(canvas.key_partnerships)),
      #("cost_structure", json.string(canvas.cost_structure)),
    ])

  let endpoint = "/api/startup/" <> uuid.to_string(startup.id) <> "/canvas"
  let response =
    simulate.browser_request(http.Put, endpoint)
    |> simulate.json_body(body)
    |> dummy.with_startup_session(context, startup)
    |> web.handle_request(context)

  assert response.status == 200
  expect_json(response)

  let body = simulate.read_body(response)
  let assert Ok(returned) = json.parse(body, startup.canvas_decoder())
  assert returned == canvas

  // the saved canvas can be fetched back
  let assert Ok(returned) = startup.get_canvas(context.database, startup.id)
  assert returned == canvas

  Nil
}

pub fn upsert_startup_canvas_replaces_all_blocks_test() -> Nil {
  use context <- server_test.with_context()

  let startup = dummy.new_startup(context.database)
  let endpoint = "/api/startup/" <> uuid.to_string(startup.id) <> "/canvas"

  let first =
    startup.Canvas(
      customer_segments: "Pequenas e médias empresas",
      value_proposition: "Reduzir custos operacionais com automação",
      channels: "Site, vendas diretas e parceiros",
      customer_relationships: "Suporte dedicado e onboarding",
      revenue_streams: "Assinatura mensal e implantação",
      key_resources: "Equipe de engenharia e infraestrutura em nuvem",
      key_activities: "Desenvolvimento, suporte e vendas",
      key_partnerships: "Provedores de nuvem e consultorias",
      cost_structure: "Folha de pagamento, nuvem e marketing",
    )

  let first_body =
    json.object([
      #("customer_segments", json.string(first.customer_segments)),
      #("value_proposition", json.string(first.value_proposition)),
      #("channels", json.string(first.channels)),
      #("customer_relationships", json.string(first.customer_relationships)),
      #("revenue_streams", json.string(first.revenue_streams)),
      #("key_resources", json.string(first.key_resources)),
      #("key_activities", json.string(first.key_activities)),
      #("key_partnerships", json.string(first.key_partnerships)),
      #("cost_structure", json.string(first.cost_structure)),
    ])

  let response =
    simulate.browser_request(http.Put, endpoint)
    |> simulate.json_body(first_body)
    |> dummy.with_startup_session(context, startup)
    |> web.handle_request(context)

  assert response.status == 200

  // a second save replaces every block
  let second =
    startup.Canvas(
      customer_segments: "Outro segmento",
      value_proposition: "",
      channels: "Marketplace",
      customer_relationships: "",
      revenue_streams: "Comissão por venda",
      key_resources: "",
      key_activities: "Curadoria de fornecedores",
      key_partnerships: "",
      cost_structure: "Marketing",
    )

  let second_body =
    json.object([
      #("customer_segments", json.string(second.customer_segments)),
      #("value_proposition", json.string(second.value_proposition)),
      #("channels", json.string(second.channels)),
      #("customer_relationships", json.string(second.customer_relationships)),
      #("revenue_streams", json.string(second.revenue_streams)),
      #("key_resources", json.string(second.key_resources)),
      #("key_activities", json.string(second.key_activities)),
      #("key_partnerships", json.string(second.key_partnerships)),
      #("cost_structure", json.string(second.cost_structure)),
    ])

  let response =
    simulate.browser_request(http.Put, endpoint)
    |> simulate.json_body(second_body)
    |> dummy.with_startup_session(context, startup)
    |> web.handle_request(context)

  assert response.status == 200
  expect_json(response)

  let body = simulate.read_body(response)
  let assert Ok(returned) = json.parse(body, startup.canvas_decoder())
  assert returned == second

  Nil
}

pub fn upsert_startup_canvas_missing_session_test() -> Nil {
  use context <- server_test.with_context()

  let startup = dummy.new_startup(context.database)
  let endpoint = "/api/startup/" <> uuid.to_string(startup.id) <> "/canvas"

  let body =
    json.object([
      #("customer_segments", json.string("")),
      #("value_proposition", json.string("")),
      #("channels", json.string("")),
      #("customer_relationships", json.string("")),
      #("revenue_streams", json.string("")),
      #("key_resources", json.string("")),
      #("key_activities", json.string("")),
      #("key_partnerships", json.string("")),
      #("cost_structure", json.string("")),
    ])

  let response =
    simulate.browser_request(http.Put, endpoint)
    |> simulate.json_body(body)
    |> web.handle_request(context)

  assert response.status == 401

  Nil
}

pub fn upsert_startup_canvas_with_company_session_test() -> Nil {
  use context <- server_test.with_context()

  let startup = dummy.new_startup(context.database)
  let company = dummy.new_company(context.database)
  let endpoint = "/api/startup/" <> uuid.to_string(startup.id) <> "/canvas"

  let body =
    json.object([
      #("customer_segments", json.string("")),
      #("value_proposition", json.string("")),
      #("channels", json.string("")),
      #("customer_relationships", json.string("")),
      #("revenue_streams", json.string("")),
      #("key_resources", json.string("")),
      #("key_activities", json.string("")),
      #("key_partnerships", json.string("")),
      #("cost_structure", json.string("")),
    ])

  let response =
    simulate.browser_request(http.Put, endpoint)
    |> simulate.json_body(body)
    |> dummy.with_company_session(context, company)
    |> web.handle_request(context)

  assert response.status == 403

  Nil
}

pub fn upsert_startup_canvas_with_other_startup_session_test() -> Nil {
  use context <- server_test.with_context()

  let startup = dummy.new_startup(context.database)
  let other = dummy.new_startup(context.database)
  let endpoint = "/api/startup/" <> uuid.to_string(startup.id) <> "/canvas"

  let body =
    json.object([
      #("customer_segments", json.string("")),
      #("value_proposition", json.string("")),
      #("channels", json.string("")),
      #("customer_relationships", json.string("")),
      #("revenue_streams", json.string("")),
      #("key_resources", json.string("")),
      #("key_activities", json.string("")),
      #("key_partnerships", json.string("")),
      #("cost_structure", json.string("")),
    ])

  let response =
    simulate.browser_request(http.Put, endpoint)
    |> simulate.json_body(body)
    |> dummy.with_startup_session(context, other)
    |> web.handle_request(context)

  assert response.status == 403

  Nil
}

pub fn upsert_startup_canvas_invalid_json_test() -> Nil {
  use context <- server_test.with_context()

  let startup = dummy.new_startup(context.database)
  let endpoint = "/api/startup/" <> uuid.to_string(startup.id) <> "/canvas"

  let response =
    simulate.browser_request(http.Put, endpoint)
    |> simulate.string_body("{not valid json")
    |> request.set_header("content-type", "application/json")
    |> dummy.with_startup_session(context, startup)
    |> web.handle_request(context)

  assert response.status == 400

  Nil
}

pub fn upsert_startup_canvas_missing_block_test() -> Nil {
  use context <- server_test.with_context()

  let startup = dummy.new_startup(context.database)
  let endpoint = "/api/startup/" <> uuid.to_string(startup.id) <> "/canvas"

  // the "cost_structure" block is missing
  let body =
    json.object([
      #("customer_segments", json.string("")),
      #("value_proposition", json.string("")),
      #("channels", json.string("")),
      #("customer_relationships", json.string("")),
      #("revenue_streams", json.string("")),
      #("key_resources", json.string("")),
      #("key_activities", json.string("")),
      #("key_partnerships", json.string("")),
    ])

  let response =
    simulate.browser_request(http.Put, endpoint)
    |> simulate.json_body(body)
    |> dummy.with_startup_session(context, startup)
    |> web.handle_request(context)

  assert response.status == 400

  Nil
}

pub fn upsert_startup_canvas_invalid_id_test() -> Nil {
  use context <- server_test.with_context()

  let startup = dummy.new_startup(context.database)

  let body =
    json.object([
      #("customer_segments", json.string("")),
      #("value_proposition", json.string("")),
      #("channels", json.string("")),
      #("customer_relationships", json.string("")),
      #("revenue_streams", json.string("")),
      #("key_resources", json.string("")),
      #("key_activities", json.string("")),
      #("key_partnerships", json.string("")),
      #("cost_structure", json.string("")),
    ])

  let response =
    simulate.browser_request(http.Put, "/api/startup/wibble/canvas")
    |> simulate.json_body(body)
    |> dummy.with_startup_session(context, startup)
    |> web.handle_request(context)

  assert response.status == 400

  Nil
}

pub fn apply_to_demand_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)
  let startup = dummy.new_startup(context.database)
  let record = dummy.new_demand(context.database, from: company.id)

  let body =
    json.object([
      #("demand", json.string(uuid.to_string(record.id))),
    ])

  let endpoint = "/api/startup/" <> uuid.to_string(startup.id) <> "/application"

  let response =
    simulate.browser_request(http.Post, endpoint)
    |> simulate.json_body(body)
    |> dummy.with_startup_session(context, startup)
    |> web.handle_request(context)

  assert response.status == 201
  expect_json(response)

  let body = simulate.read_body(response)
  let assert Ok(returned) = json.parse(body, demand.application_decoder())

  assert returned.demand == record.id
  assert returned.startup == startup.id
  assert returned.status == demand.Pending

  Nil
}

pub fn apply_to_closed_demand_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)
  let startup = dummy.new_startup(context.database)
  let record = dummy.new_demand(context.database, from: company.id)

  let assert Ok(_) = demand.close(context.database, record.id)

  let body =
    json.object([
      #("demand", json.string(uuid.to_string(record.id))),
    ])

  let endpoint = "/api/startup/" <> uuid.to_string(startup.id) <> "/application"

  let response =
    simulate.browser_request(http.Post, endpoint)
    |> simulate.json_body(body)
    |> dummy.with_startup_session(context, startup)
    |> web.handle_request(context)

  assert response.status == 400

  Nil
}

pub fn apply_to_demand_duplicate_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)
  let startup = dummy.new_startup(context.database)
  let record = dummy.new_demand(context.database, from: company.id)

  let assert Ok(_) =
    startup.apply_to_demand(context.database, startup.id, apply_to: record.id)

  let body =
    json.object([
      #("demand", json.string(uuid.to_string(record.id))),
    ])

  let endpoint = "/api/startup/" <> uuid.to_string(startup.id) <> "/application"

  let response =
    simulate.browser_request(http.Post, endpoint)
    |> simulate.json_body(body)
    |> dummy.with_startup_session(context, startup)
    |> web.handle_request(context)

  assert response.status == 409

  Nil
}

pub fn apply_to_demand_invalid_body_test() -> Nil {
  use context <- server_test.with_context()

  let startup = dummy.new_startup(context.database)

  let body =
    json.object([
      #("demand", json.string("wibble")),
    ])

  let endpoint = "/api/startup/" <> uuid.to_string(startup.id) <> "/application"

  let response =
    simulate.browser_request(http.Post, endpoint)
    |> simulate.json_body(body)
    |> dummy.with_startup_session(context, startup)
    |> web.handle_request(context)

  assert response.status == 400

  Nil
}

pub fn apply_to_demand_requires_matching_session_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)
  let startup_a = dummy.new_startup(context.database)
  let startup_b = dummy.new_startup(context.database)
  let record = dummy.new_demand(context.database, from: company.id)

  let body =
    json.object([
      #("demand", json.string(uuid.to_string(record.id))),
    ])

  let endpoint =
    "/api/startup/" <> uuid.to_string(startup_a.id) <> "/application"

  // no session
  let response =
    simulate.browser_request(http.Post, endpoint)
    |> simulate.json_body(body)
    |> web.handle_request(context)
  assert response.status == 401

  // company session
  let response =
    simulate.browser_request(http.Post, endpoint)
    |> simulate.json_body(body)
    |> dummy.with_company_session(context, company)
    |> web.handle_request(context)
  assert response.status == 403

  // a different startup session
  let response =
    simulate.browser_request(http.Post, endpoint)
    |> simulate.json_body(body)
    |> dummy.with_startup_session(context, startup_b)
    |> web.handle_request(context)
  assert response.status == 403

  Nil
}

pub fn withdraw_application_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)
  let startup = dummy.new_startup(context.database)
  let record = dummy.new_demand(context.database, from: company.id)

  let assert Ok(applied) =
    startup.apply_to_demand(context.database, startup.id, apply_to: record.id)

  let endpoint =
    "/api/startup/"
    <> uuid.to_string(startup.id)
    <> "/application/"
    <> uuid.to_string(record.id)

  let response =
    simulate.browser_request(http.Delete, endpoint)
    |> dummy.with_startup_session(context, startup)
    |> web.handle_request(context)

  assert response.status == 200
  expect_json(response)

  let body = simulate.read_body(response)
  let assert Ok(returned) = json.parse(body, demand.application_decoder())

  assert returned.demand == record.id
  assert returned.startup == startup.id
  assert returned.status == demand.Pending
  assert returned.created_at == applied.created_at

  Nil
}

pub fn withdraw_missing_application_test() -> Nil {
  use context <- server_test.with_context()

  let startup = dummy.new_startup(context.database)
  let demand_id = uuid.v7()

  let endpoint =
    "/api/startup/"
    <> uuid.to_string(startup.id)
    <> "/application/"
    <> uuid.to_string(demand_id)

  let response =
    simulate.browser_request(http.Delete, endpoint)
    |> dummy.with_startup_session(context, startup)
    |> web.handle_request(context)

  assert response.status == 404

  Nil
}

pub fn withdraw_application_requires_matching_session_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)
  let startup_a = dummy.new_startup(context.database)
  let startup_b = dummy.new_startup(context.database)
  let record = dummy.new_demand(context.database, from: company.id)

  let assert Ok(_) =
    startup.apply_to_demand(context.database, startup_a.id, apply_to: record.id)

  let endpoint =
    "/api/startup/"
    <> uuid.to_string(startup_a.id)
    <> "/application/"
    <> uuid.to_string(record.id)

  // no session
  let response =
    simulate.browser_request(http.Delete, endpoint)
    |> web.handle_request(context)
  assert response.status == 401

  // company session
  let response =
    simulate.browser_request(http.Delete, endpoint)
    |> dummy.with_company_session(context, company)
    |> web.handle_request(context)
  assert response.status == 403

  // a different startup session
  let response =
    simulate.browser_request(http.Delete, endpoint)
    |> dummy.with_startup_session(context, startup_b)
    |> web.handle_request(context)
  assert response.status == 403

  Nil
}

pub fn accept_application_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)
  let startup = dummy.new_startup(context.database)
  let record = dummy.new_demand(context.database, from: company.id)

  let assert Ok(applied) =
    startup.apply_to_demand(context.database, startup.id, apply_to: record.id)

  let body =
    json.object([
      #("status", json.string("accepted")),
    ])

  let endpoint =
    "/api/company/demand/"
    <> uuid.to_string(record.id)
    <> "/application/"
    <> uuid.to_string(startup.id)

  let response =
    simulate.browser_request(http.Patch, endpoint)
    |> simulate.json_body(body)
    |> dummy.with_company_session(context, company)
    |> web.handle_request(context)

  assert response.status == 200
  expect_json(response)

  let body = simulate.read_body(response)
  let assert Ok(returned) = json.parse(body, demand.application_decoder())

  assert returned.demand == record.id
  assert returned.startup == startup.id
  assert returned.status == demand.Accepted
  assert returned.created_at == applied.created_at

  Nil
}

pub fn decline_application_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)
  let startup = dummy.new_startup(context.database)
  let record = dummy.new_demand(context.database, from: company.id)

  let assert Ok(_) =
    startup.apply_to_demand(context.database, startup.id, apply_to: record.id)

  let body =
    json.object([
      #("status", json.string("declined")),
    ])

  let endpoint =
    "/api/company/demand/"
    <> uuid.to_string(record.id)
    <> "/application/"
    <> uuid.to_string(startup.id)

  let response =
    simulate.browser_request(http.Patch, endpoint)
    |> simulate.json_body(body)
    |> dummy.with_company_session(context, company)
    |> web.handle_request(context)

  assert response.status == 200
  expect_json(response)

  let body = simulate.read_body(response)
  let assert Ok(returned) = json.parse(body, demand.application_decoder())

  assert returned.status == demand.Declined

  Nil
}

pub fn update_application_invalid_status_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)
  let startup = dummy.new_startup(context.database)
  let record = dummy.new_demand(context.database, from: company.id)

  let assert Ok(_) =
    startup.apply_to_demand(context.database, startup.id, apply_to: record.id)

  let body =
    json.object([
      #("status", json.string("pending")),
    ])

  let endpoint =
    "/api/company/demand/"
    <> uuid.to_string(record.id)
    <> "/application/"
    <> uuid.to_string(startup.id)

  let response =
    simulate.browser_request(http.Patch, endpoint)
    |> simulate.json_body(body)
    |> dummy.with_company_session(context, company)
    |> web.handle_request(context)

  assert response.status == 400

  Nil
}

pub fn update_application_requires_demand_owner_test() -> Nil {
  use context <- server_test.with_context()

  let owner = dummy.new_company(context.database)
  let other = dummy.new_company(context.database)
  let startup = dummy.new_startup(context.database)
  let record = dummy.new_demand(context.database, from: owner.id)

  let assert Ok(_) =
    startup.apply_to_demand(context.database, startup.id, apply_to: record.id)

  let body =
    json.object([
      #("status", json.string("accepted")),
    ])

  let endpoint =
    "/api/company/demand/"
    <> uuid.to_string(record.id)
    <> "/application/"
    <> uuid.to_string(startup.id)

  // no session
  let response =
    simulate.browser_request(http.Patch, endpoint)
    |> simulate.json_body(body)
    |> web.handle_request(context)
  assert response.status == 401

  // startup session
  let response =
    simulate.browser_request(http.Patch, endpoint)
    |> simulate.json_body(body)
    |> dummy.with_startup_session(context, startup)
    |> web.handle_request(context)
  assert response.status == 403

  // a different company's session
  let response =
    simulate.browser_request(http.Patch, endpoint)
    |> simulate.json_body(body)
    |> dummy.with_company_session(context, other)
    |> web.handle_request(context)
  assert response.status == 403

  Nil
}

pub fn update_missing_application_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)
  let startup = dummy.new_startup(context.database)
  let record = dummy.new_demand(context.database, from: company.id)

  let body =
    json.object([
      #("status", json.string("accepted")),
    ])

  let endpoint =
    "/api/company/demand/"
    <> uuid.to_string(record.id)
    <> "/application/"
    <> uuid.to_string(startup.id)

  let response =
    simulate.browser_request(http.Patch, endpoint)
    |> simulate.json_body(body)
    |> dummy.with_company_session(context, company)
    |> web.handle_request(context)

  assert response.status == 404

  Nil
}

pub fn get_demand_applications_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)
  let startup_a = dummy.new_startup(context.database)
  let startup_b = dummy.new_startup(context.database)
  let demand = dummy.new_demand(context.database, from: company.id)

  let assert Ok(_) =
    startup.apply_to_demand(context.database, startup_a.id, apply_to: demand.id)

  let assert Ok(_) =
    startup.apply_to_demand(context.database, startup_b.id, apply_to: demand.id)

  let assert Ok(_) =
    demand.accept_application(context.database, demand.id, from: startup_b.id)

  let endpoint =
    "/api/company/demand/" <> uuid.to_string(demand.id) <> "/application"

  let response =
    simulate.browser_request(http.Get, endpoint)
    |> dummy.with_company_session(context, company)
    |> web.handle_request(context)

  assert response.status == 200
  expect_json(response)

  let body = simulate.read_body(response)
  let assert Ok(returned) =
    json.parse(body, decode.list(demand.application_decoder()))

  assert list.length(returned) == 2

  assert list.any(returned, fn(application) {
    application.startup == startup_a.id && application.status == demand.Pending
  })

  assert list.any(returned, fn(application) {
    application.startup == startup_b.id && application.status == demand.Accepted
  })

  Nil
}

pub fn get_demand_applications_empty_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)
  let record = dummy.new_demand(context.database, from: company.id)

  let endpoint =
    "/api/company/demand/" <> uuid.to_string(record.id) <> "/application"

  let response =
    simulate.browser_request(http.Get, endpoint)
    |> dummy.with_company_session(context, company)
    |> web.handle_request(context)

  assert response.status == 200
  expect_json(response)

  let body = simulate.read_body(response)
  let assert Ok([]) =
    json.parse(body, decode.list(demand.application_decoder()))

  Nil
}

pub fn get_demand_applications_requires_demand_owner_test() -> Nil {
  use context <- server_test.with_context()

  let owner = dummy.new_company(context.database)
  let other = dummy.new_company(context.database)
  let startup = dummy.new_startup(context.database)
  let record = dummy.new_demand(context.database, from: owner.id)
  let missing_id = uuid.v7()

  let endpoint =
    "/api/company/demand/" <> uuid.to_string(record.id) <> "/application"

  // no session
  let response =
    simulate.browser_request(http.Get, endpoint)
    |> web.handle_request(context)
  assert response.status == 401

  // startup session
  let response =
    simulate.browser_request(http.Get, endpoint)
    |> dummy.with_startup_session(context, startup)
    |> web.handle_request(context)
  assert response.status == 403

  // a different company's session
  let response =
    simulate.browser_request(http.Get, endpoint)
    |> dummy.with_company_session(context, other)
    |> web.handle_request(context)
  assert response.status == 403

  // missing demand
  let missing_endpoint =
    "/api/company/demand/" <> uuid.to_string(missing_id) <> "/application"

  let response =
    simulate.browser_request(http.Get, missing_endpoint)
    |> dummy.with_company_session(context, owner)
    |> web.handle_request(context)
  assert response.status == 404

  // invalid UUID
  let response =
    simulate.browser_request(http.Get, "/api/company/demand/wibble/application")
    |> dummy.with_company_session(context, owner)
    |> web.handle_request(context)
  assert response.status == 400

  Nil
}

pub fn browse_open_demands_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)
  let demand_a = dummy.new_demand(context.database, from: company.id)
  let demand_b = dummy.new_demand(context.database, from: company.id)

  let query = [
    #("limit", "100"),
    #("offset", "0"),
    #("status", "open"),
  ]

  let response =
    simulate.browser_request(http.Get, "/api/company/demand/browse")
    |> request.set_query(query)
    |> web.handle_request(context)

  assert response.status == 200
  expect_json(response)

  let body = simulate.read_body(response)
  let assert Ok(returned) = json.parse(body, decode.list(demand.decoder()))

  // newest demands come first
  assert returned == [demand_b, demand_a]

  Nil
}

pub fn browse_open_demands_excludes_closed_and_canceled_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)
  let open = dummy.new_demand(context.database, from: company.id)

  let closed = dummy.new_demand(context.database, from: company.id)
  let assert Ok(_) = demand.close(context.database, closed.id)

  let canceled = dummy.new_demand(context.database, from: company.id)
  let assert Ok(_) = demand.cancel(context.database, canceled.id)

  let query = [
    #("limit", "100"),
    #("offset", "0"),
    #("status", "open"),
  ]

  let response =
    simulate.browser_request(http.Get, "/api/company/demand/browse")
    |> request.set_query(query)
    |> web.handle_request(context)

  assert response.status == 200
  expect_json(response)

  let body = simulate.read_body(response)
  let assert Ok(returned) = json.parse(body, decode.list(demand.decoder()))

  assert returned == [open]

  Nil
}

pub fn browse_open_demands_pagination_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)
  let demand_a = dummy.new_demand(context.database, from: company.id)
  let demand_b = dummy.new_demand(context.database, from: company.id)
  let demand_c = dummy.new_demand(context.database, from: company.id)

  // first page
  let query = [
    #("limit", "2"),
    #("offset", "0"),
    #("status", "open"),
  ]

  let response =
    simulate.browser_request(http.Get, "/api/company/demand/browse")
    |> request.set_query(query)
    |> web.handle_request(context)

  assert response.status == 200
  let body = simulate.read_body(response)
  let assert Ok(first_page) = json.parse(body, decode.list(demand.decoder()))
  assert first_page == [demand_c, demand_b]

  // last page
  let query = [
    #("limit", "2"),
    #("offset", "2"),
    #("status", "open"),
  ]

  let response =
    simulate.browser_request(http.Get, "/api/company/demand/browse")
    |> request.set_query(query)
    |> web.handle_request(context)

  assert response.status == 200
  let body = simulate.read_body(response)
  let assert Ok(second_page) = json.parse(body, decode.list(demand.decoder()))
  assert second_page == [demand_a]

  // past the end
  let query = [
    #("limit", "2"),
    #("offset", "10"),
    #("status", "open"),
  ]

  let response =
    simulate.browser_request(http.Get, "/api/company/demand/browse")
    |> request.set_query(query)
    |> web.handle_request(context)

  assert response.status == 200
  let body = simulate.read_body(response)
  let assert Ok([]) = json.parse(body, decode.list(demand.decoder()))

  Nil
}

pub fn browse_open_demands_empty_test() -> Nil {
  use context <- server_test.with_context()

  let query = [
    #("limit", "100"),
    #("offset", "0"),
    #("status", "open"),
  ]

  let response =
    simulate.browser_request(http.Get, "/api/company/demand/browse")
    |> request.set_query(query)
    |> web.handle_request(context)

  assert response.status == 200
  expect_json(response)

  let body = simulate.read_body(response)
  let assert Ok([]) = json.parse(body, decode.list(demand.decoder()))

  Nil
}

pub fn browse_open_demands_missing_query_test() -> Nil {
  use context <- server_test.with_context()

  let response =
    simulate.browser_request(http.Get, "/api/company/demand/browse")
    |> web.handle_request(context)

  assert response.status == 400

  Nil
}

pub fn browse_open_demands_invalid_query_test() -> Nil {
  use context <- server_test.with_context()

  let query = [
    #("limit", "wibble"),
    //          ^^^^^^
    #("offset", "0"),
    #("status", "open"),
  ]

  let response =
    simulate.browser_request(http.Get, "/api/company/demand/browse")
    |> request.set_query(query)
    |> web.handle_request(context)

  assert response.status == 400

  Nil
}

pub fn browse_open_demands_invalid_status_test() -> Nil {
  use context <- server_test.with_context()

  // missing status
  let response =
    simulate.browser_request(http.Get, "/api/company/demand/browse")
    |> request.set_query([#("limit", "10"), #("offset", "0")])
    |> web.handle_request(context)

  assert response.status == 400

  // a status other than "open"
  let query = [
    #("limit", "10"),
    #("offset", "0"),
    #("status", "closed"),
    //           ^^^^^^
  ]

  let response =
    simulate.browser_request(http.Get, "/api/company/demand/browse")
    |> request.set_query(query)
    |> web.handle_request(context)

  assert response.status == 400

  Nil
}

pub fn delete_demand_requires_auth_test() -> Nil {
  use context <- server_test.with_context()

  let owner = dummy.new_company(context.database)
  let other = dummy.new_company(context.database)
  let d = dummy.new_demand(context.database, owner.id)
  let endpoint = "/api/company/demand/" <> uuid.to_string(d.id)

  // Unauthenticated -> 401
  let res_401 =
    simulate.browser_request(http.Delete, endpoint)
    |> web.handle_request(context)
  assert res_401.status == 401

  // Different company -> 403
  let res_403 =
    simulate.browser_request(http.Delete, endpoint)
    |> dummy.with_company_session(context, other)
    |> web.handle_request(context)
  assert res_403.status == 403

  Nil
}

pub fn unassign_expertise_requires_auth_test() -> Nil {
  use context <- server_test.with_context()

  let s1 = dummy.new_startup(context.database)
  let s2 = dummy.new_startup(context.database)
  let exp = dummy.new_expertise(context.database)
  let assert Ok(_) =
    startup.assign_expertise(context.database, s1.id, assign: exp.id)

  let endpoint =
    "/api/startup/"
    <> uuid.to_string(s1.id)
    <> "/expertise/"
    <> uuid.to_string(exp.id)

  // Unauthenticated -> 401
  let res_401 =
    simulate.browser_request(http.Delete, endpoint)
    |> web.handle_request(context)
  assert res_401.status == 401

  // Different startup -> 403
  let res_403 =
    simulate.browser_request(http.Delete, endpoint)
    |> dummy.with_startup_session(context, s2)
    |> web.handle_request(context)
  assert res_403.status == 403

  Nil
}

pub fn update_demand_status_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)
  let d = dummy.new_demand(context.database, company.id)

  let response =
    simulate.browser_request(
      http.Patch,
      "/api/company/demand/" <> uuid.to_string(d.id) <> "/status",
    )
    |> simulate.json_body(json.object([#("status", json.string("closed"))]))
    |> dummy.with_company_session(context, company)
    |> web.handle_request(context)

  assert response.status == 200
  let assert Ok(updated) =
    json.parse(simulate.read_body(response), demand.decoder())
  assert updated.status == demand.Closed

  Nil
}

pub fn get_startup_applications_test() -> Nil {
  use context <- server_test.with_context()

  let company = dummy.new_company(context.database)
  let s = dummy.new_startup(context.database)
  let d = dummy.new_demand(context.database, company.id)
  let assert Ok(_) =
    startup.apply_to_demand(context.database, s.id, apply_to: d.id)

  let response =
    simulate.browser_request(
      http.Get,
      "/api/startup/" <> uuid.to_string(s.id) <> "/application",
    )
    |> dummy.with_startup_session(context, s)
    |> web.handle_request(context)

  assert response.status == 200
  let assert Ok(apps) =
    json.parse(
      simulate.read_body(response),
      decode.list(demand.application_decoder()),
    )
  assert list.length(apps) == 1

  Nil
}

pub fn admin_metrics_and_recommendations_test() -> Nil {
  use context <- server_test.with_context()

  let admin_acc = dummy.new_admin(context.database)
  let company = dummy.new_company(context.database)
  let s = dummy.new_startup(context.database)
  let d = dummy.new_demand(context.database, company.id)
  let seg = dummy.new_segment(context.database)

  let assert Ok(_) =
    demand.assign_segment(context.database, d.id, assign: seg.id)
  let assert Ok(_) =
    startup.assign_segment(context.database, s.id, assign: seg.id)

  // Admin metrics
  let res_metrics =
    simulate.browser_request(http.Get, "/api/admin/metrics")
    |> dummy.with_admin_session(context, admin_acc)
    |> web.handle_request(context)
  assert res_metrics.status == 200

  // Company demand recommendations
  let res_rec =
    simulate.browser_request(
      http.Get,
      "/api/company/demand/" <> uuid.to_string(d.id) <> "/recommendations",
    )
    |> dummy.with_company_session(context, company)
    |> web.handle_request(context)
  assert res_rec.status == 200

  // Startup demand recommendations
  let res_s_rec =
    simulate.browser_request(
      http.Get,
      "/api/startup/" <> uuid.to_string(s.id) <> "/recommendations",
    )
    |> dummy.with_startup_session(context, s)
    |> web.handle_request(context)
  assert res_s_rec.status == 200

  // Current LGPD policy
  let res_policy =
    simulate.browser_request(http.Get, "/api/lgpd/policy/current")
    |> web.handle_request(context)
  assert res_policy.status == 200

  Nil
}
