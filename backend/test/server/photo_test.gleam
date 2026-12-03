import gleam/bit_array
import gleam/http
import gleam/json
import server/dummy
import server/web
import server_test
import wisp/simulate
import youid/uuid

const png = <<0x89, "PNG":utf8, 0x0D, 0x0A, 0x1A, 0x0A, 1, 2, 3>>

fn upload(content_type: String, data: BitArray) -> json.Json {
  json.object([
    #("content_type", json.string(content_type)),
    #("data", json.string(bit_array.base64_encode(data, True))),
  ])
}

pub fn startup_photo_lifecycle_test() -> Nil {
  use context <- server_test.with_context()
  let startup = dummy.new_startup(context.database)
  let path = "/api/startup/" <> uuid.to_string(startup.id) <> "/photo"

  let missing =
    simulate.browser_request(http.Get, path)
    |> web.handle_request(context)
  assert missing.status == 404

  let saved =
    simulate.browser_request(http.Put, path)
    |> simulate.json_body(upload("image/png", png))
    |> dummy.with_startup_session(context, startup)
    |> web.handle_request(context)
  assert saved.status == 204

  // anyone can see it, without a session
  let public =
    simulate.browser_request(http.Get, path)
    |> web.handle_request(context)
  assert public.status == 200
  assert simulate.read_body_bits(public) == png

  let removed =
    simulate.browser_request(http.Delete, path)
    |> dummy.with_startup_session(context, startup)
    |> web.handle_request(context)
  assert removed.status == 204

  let gone =
    simulate.browser_request(http.Get, path)
    |> web.handle_request(context)
  assert gone.status == 404

  Nil
}

pub fn photo_of_another_account_is_protected_test() -> Nil {
  use context <- server_test.with_context()
  let owner = dummy.new_startup(context.database)
  let intruder = dummy.new_startup(context.database)
  let path = "/api/startup/" <> uuid.to_string(owner.id) <> "/photo"

  let anonymous =
    simulate.browser_request(http.Put, path)
    |> simulate.json_body(upload("image/png", png))
    |> web.handle_request(context)
  assert anonymous.status == 401

  let forbidden =
    simulate.browser_request(http.Put, path)
    |> simulate.json_body(upload("image/png", png))
    |> dummy.with_startup_session(context, intruder)
    |> web.handle_request(context)
  assert forbidden.status == 403

  Nil
}

pub fn photo_rejects_files_that_are_not_images_test() -> Nil {
  use context <- server_test.with_context()
  let company = dummy.new_company(context.database)
  let path = "/api/company/" <> uuid.to_string(company.id) <> "/photo"

  let response =
    simulate.browser_request(http.Put, path)
    |> simulate.json_body(upload("image/png", <<"<script>":utf8>>))
    |> dummy.with_company_session(context, company)
    |> web.handle_request(context)
  assert response.status == 415

  Nil
}

pub fn admin_photo_test() -> Nil {
  use context <- server_test.with_context()
  let admin = dummy.new_admin(context.database)
  let path = "/api/admin/" <> uuid.to_string(admin.id) <> "/photo"

  let saved =
    simulate.browser_request(http.Put, path)
    |> simulate.json_body(upload("image/png", png))
    |> dummy.with_admin_session(context, admin)
    |> web.handle_request(context)
  assert saved.status == 204

  let public =
    simulate.browser_request(http.Get, path)
    |> web.handle_request(context)
  assert public.status == 200

  Nil
}

pub fn startup_cover_lifecycle_test() -> Nil {
  use context <- server_test.with_context()
  let startup = dummy.new_startup(context.database)
  let path = "/api/startup/" <> uuid.to_string(startup.id) <> "/cover"

  let saved =
    simulate.browser_request(http.Put, path)
    |> simulate.json_body(upload("image/png", png))
    |> dummy.with_startup_session(context, startup)
    |> web.handle_request(context)
  assert saved.status == 204

  let public =
    simulate.browser_request(http.Get, path)
    |> web.handle_request(context)
  assert public.status == 200
  assert simulate.read_body_bits(public) == png

  let removed =
    simulate.browser_request(http.Delete, path)
    |> dummy.with_startup_session(context, startup)
    |> web.handle_request(context)
  assert removed.status == 204

  Nil
}

pub fn cover_is_protected_and_limited_in_size_test() -> Nil {
  use context <- server_test.with_context()
  let owner = dummy.new_company(context.database)
  let intruder = dummy.new_company(context.database)
  let path = "/api/company/" <> uuid.to_string(owner.id) <> "/cover"

  let forbidden =
    simulate.browser_request(http.Put, path)
    |> simulate.json_body(upload("image/png", png))
    |> dummy.with_company_session(context, intruder)
    |> web.handle_request(context)
  assert forbidden.status == 403

  let huge = <<png:bits, 0:size(2_500_000)>>
  let too_large =
    simulate.browser_request(http.Put, path)
    |> simulate.json_body(upload("image/png", huge))
    |> dummy.with_company_session(context, owner)
    |> web.handle_request(context)
  assert too_large.status == 413

  Nil
}
