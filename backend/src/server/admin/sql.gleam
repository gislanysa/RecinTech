//// This module contains the code to run the sql queries defined in
//// `./src/server/admin/sql`.
//// > 🐿️ This module was generated automatically using v4.7.0 of
//// > the [squirrel package](https://github.com/giacomocavalieri/squirrel).
////

import gleam/dynamic/decode
import gleam/time/timestamp.{type Timestamp}
import pog
import youid/uuid.{type Uuid}

/// A row you get from running the `check_empty` query
/// defined in `./src/server/admin/sql/check_empty.sql`.
///
/// > 🐿️ This type definition was generated automatically using v4.7.0 of the
/// > [squirrel package](https://github.com/giacomocavalieri/squirrel).
///
pub type CheckEmptyRow {
  CheckEmptyRow(found: Int)
}

/// return a row if a table is not empty
///
/// > 🐿️ This function was generated automatically using v4.7.0 of
/// > the [squirrel package](https://github.com/giacomocavalieri/squirrel).
///
pub fn check_empty(
  db: pog.Connection,
) -> Result(pog.Returned(CheckEmptyRow), pog.QueryError) {
  let decoder = {
    use found <- decode.field(0, decode.int)
    decode.success(CheckEmptyRow(found:))
  }

  "-- return a row if a table is not empty
SELECT
    1 AS found
FROM
    public.admin_user;
"
  |> pog.query
  |> pog.returning(decoder)
  |> pog.execute(db)
}

/// A row you get from running the `get` query
/// defined in `./src/server/admin/sql/get.sql`.
///
/// > 🐿️ This type definition was generated automatically using v4.7.0 of the
/// > [squirrel package](https://github.com/giacomocavalieri/squirrel).
///
pub type GetRow {
  GetRow(
    id: Uuid,
    name: String,
    email: String,
    assigned_role: String,
    is_active: Bool,
    created_at: Timestamp,
    updated_at: Timestamp,
  )
}

/// find an admin by its ID
///
/// > 🐿️ This function was generated automatically using v4.7.0 of
/// > the [squirrel package](https://github.com/giacomocavalieri/squirrel).
///
pub fn get(
  db: pog.Connection,
  arg_1: Uuid,
) -> Result(pog.Returned(GetRow), pog.QueryError) {
  let decoder = {
    use id <- decode.field(0, uuid_decoder())
    use name <- decode.field(1, decode.string)
    use email <- decode.field(2, decode.string)
    use assigned_role <- decode.field(3, decode.string)
    use is_active <- decode.field(4, decode.bool)
    use created_at <- decode.field(5, pog.timestamp_decoder())
    use updated_at <- decode.field(6, pog.timestamp_decoder())
    decode.success(GetRow(
      id:,
      name:,
      email:,
      assigned_role:,
      is_active:,
      created_at:,
      updated_at:,
    ))
  }

  "-- find an admin by its ID
SELECT
    admin_user.id,
    admin_user.name,
    admin_user.email,
    admin_user.assigned_role,
    admin_user.is_active,
    admin_user.created_at,
    admin_user.updated_at
FROM
    public.admin_user
WHERE
    admin_user.id = $1::uuid
"
  |> pog.query
  |> pog.parameter(pog.text(uuid.to_string(arg_1)))
  |> pog.returning(decoder)
  |> pog.execute(db)
}

/// A row you get from running the `get_credentials` query
/// defined in `./src/server/admin/sql/get_credentials.sql`.
///
/// > 🐿️ This type definition was generated automatically using v4.7.0 of the
/// > [squirrel package](https://github.com/giacomocavalieri/squirrel).
///
pub type GetCredentialsRow {
  GetCredentialsRow(id: Uuid, password_hash: String, is_active: Bool)
}

/// select admin id and credentials
///
/// > 🐿️ This function was generated automatically using v4.7.0 of
/// > the [squirrel package](https://github.com/giacomocavalieri/squirrel).
///
pub fn get_credentials(
  db: pog.Connection,
  arg_1: String,
) -> Result(pog.Returned(GetCredentialsRow), pog.QueryError) {
  let decoder = {
    use id <- decode.field(0, uuid_decoder())
    use password_hash <- decode.field(1, decode.string)
    use is_active <- decode.field(2, decode.bool)
    decode.success(GetCredentialsRow(id:, password_hash:, is_active:))
  }

  "-- select admin id and credentials
SELECT
    admin_user.id,
    admin_user.password_hash,
    admin_user.is_active
FROM
    public.admin_user
WHERE
    admin_user.email = $1::text;
"
  |> pog.query
  |> pog.parameter(pog.text(arg_1))
  |> pog.returning(decoder)
  |> pog.execute(db)
}

/// A row you get from running the `register` query
/// defined in `./src/server/admin/sql/register.sql`.
///
/// > 🐿️ This type definition was generated automatically using v4.7.0 of the
/// > [squirrel package](https://github.com/giacomocavalieri/squirrel).
///
pub type RegisterRow {
  RegisterRow(
    id: Uuid,
    name: String,
    email: String,
    assigned_role: String,
    is_active: Bool,
    created_at: Timestamp,
    updated_at: Timestamp,
  )
}

/// register a new admin user
///
/// > 🐿️ This function was generated automatically using v4.7.0 of
/// > the [squirrel package](https://github.com/giacomocavalieri/squirrel).
///
pub fn register(
  db: pog.Connection,
  arg_1: String,
  arg_2: String,
  arg_3: String,
  arg_4: String,
) -> Result(pog.Returned(RegisterRow), pog.QueryError) {
  let decoder = {
    use id <- decode.field(0, uuid_decoder())
    use name <- decode.field(1, decode.string)
    use email <- decode.field(2, decode.string)
    use assigned_role <- decode.field(3, decode.string)
    use is_active <- decode.field(4, decode.bool)
    use created_at <- decode.field(5, pog.timestamp_decoder())
    use updated_at <- decode.field(6, pog.timestamp_decoder())
    decode.success(RegisterRow(
      id:,
      name:,
      email:,
      assigned_role:,
      is_active:,
      created_at:,
      updated_at:,
    ))
  }

  "-- register a new admin user
INSERT INTO
    admin_user(name, email, password_hash, assigned_role)
VALUES
    ($1::text, $2::text, $3::text, $4::text)
RETURNING
    id,
    name,
    email,
    assigned_role,
    is_active,
    created_at,
    updated_at;
"
  |> pog.query
  |> pog.parameter(pog.text(arg_1))
  |> pog.parameter(pog.text(arg_2))
  |> pog.parameter(pog.text(arg_3))
  |> pog.parameter(pog.text(arg_4))
  |> pog.returning(decoder)
  |> pog.execute(db)
}

// --- Encoding/decoding utils -------------------------------------------------

/// A decoder to decode `Uuid`s coming from a Postgres query.
///
fn uuid_decoder() {
  use bit_array <- decode.then(decode.bit_array)
  case uuid.from_bit_array(bit_array) {
    Ok(uuid) -> decode.success(uuid)
    Error(_) -> decode.failure(uuid.v7(), "Uuid")
  }
}
