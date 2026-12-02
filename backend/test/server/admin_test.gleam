import gleam/json
import server/admin
import server/dummy
import server_test
import youid/uuid

pub fn register_admin_test() -> Nil {
  use context <- server_test.with_context()

  let name = "John Admin"
  let email = dummy.new_email()
  let password = "wibble"
  let role = "Developer"

  let assert Ok(returned) =
    admin.register(
      context.database,
      name:,
      email:,
      password:,
      assigned_role: role,
    )

  assert uuid.version(returned.id) == uuid.V7

  assert returned
    == admin.Admin(
      id: returned.id,
      name:,
      email:,
      role:,
      is_active: True,
      created_at: returned.created_at,
      updated_at: returned.updated_at,
    )

  Nil
}

pub fn register_admin_email_conflict_test() -> Nil {
  use context <- server_test.with_context()

  let email = dummy.new_email()

  let assert Ok(_) =
    admin.register(
      context.database,
      name: "Admin One",
      email: email,
      password: "wibble",
      assigned_role: "Developer",
    )

  let assert Error(admin.EmailConflict(returned)) =
    admin.register(
      context.database,
      name: "Admin Two",
      email: email,
      password: "wobble",
      assigned_role: "Manager",
    )

  assert returned == email as "returned conflicted Email"

  Nil
}

pub fn verify_admin_test() -> Nil {
  use context <- server_test.with_context()

  let admin = dummy.new_admin(context.database)
  let assert Ok(returned) =
    admin.verify(context.database, email: admin.email, password: dummy.password)

  assert returned == admin as "return admin data"

  Nil
}

pub fn verify_admin_wrong_password_test() -> Nil {
  use context <- server_test.with_context()

  let admin = dummy.new_admin(context.database)
  let assert Error(admin.WrongPassword) =
    admin.verify(
      context.database,
      email: admin.email,
      password: "not-the-password",
    )

  Nil
}

pub fn verify_admin_missing_email_test() -> Nil {
  use context <- server_test.with_context()

  let email = dummy.new_email()
  let assert Error(admin.EmailNotFound(returned)) =
    admin.verify(context.database, email: email, password: "not-the-password")

  assert returned == email

  Nil
}

pub fn get_admin_test() -> Nil {
  use context <- server_test.with_context()

  let admin = dummy.new_admin(context.database)
  let assert Ok(returned) = admin.get(context.database, admin.id)

  assert returned == admin as "returned correct admin"

  Nil
}

pub fn get_missing_admin_test() -> Nil {
  use context <- server_test.with_context()

  let id = uuid.v7()
  let assert Error(admin.NotFound(returned)) = admin.get(context.database, id)

  assert returned == id

  Nil
}

pub fn admin_json_roundtrip_test() -> Nil {
  use context <- server_test.with_context()

  let admin = dummy.new_admin(context.database)
  let encoded = admin.to_json(admin) |> json.to_string

  let assert Ok(decoded) = json.parse(encoded, admin.decoder())
  assert decoded == admin

  Nil
}
