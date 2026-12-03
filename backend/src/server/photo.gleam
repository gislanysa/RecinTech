//// Profile photos of Startups, Companies and Admins, plus the cover banner of
//// Startups and Companies.
////
//// Images live in PostgreSQL, one table per account type and kind, with one row
//// per account: a new upload replaces the old one, and deleting the account
//// also deletes its images (`ON DELETE CASCADE`).

import gleam/bit_array
import gleam/dynamic/decode
import gleam/list
import gleam/result
import pog
import youid/uuid

/// Largest accepted photo, in bytes. The frontend sends a small square, so this
/// leaves plenty of room.
pub const max_size = 524_288

/// Largest accepted cover, in bytes. The frontend compresses it below this.
pub const max_cover_size = 307_200

/// Which image of which kind of account.
pub type Owner {
  StartupOwner
  CompanyOwner
  AdminOwner
  StartupCover
  CompanyCover
}

/// A stored image.
pub type Photo {
  Photo(content_type: String, data: BitArray)
}

pub type PhotoError {
  /// The account has no photo.
  NotFound
  /// The payload is not valid base64.
  InvalidEncoding
  /// The image is not a JPEG, PNG or WebP matching its declared type.
  UnsupportedImage
  /// The image is larger than the limit for its kind.
  TooLarge
  DatabaseError(pog.QueryError)
}

/// Decode and validate an uploaded image before it reaches the database.
pub fn parse(
  owner: Owner,
  content_type content_type: String,
  base64 base64: String,
) -> Result(Photo, PhotoError) {
  use data <- result.try(
    bit_array.base64_decode(base64)
    |> result.replace_error(InvalidEncoding),
  )

  case bit_array.byte_size(data) > size_limit(owner) {
    True -> Error(TooLarge)
    False ->
      // The first bytes must agree with the declared type: never trust the
      // client's word for what is going to be served back to other users.
      case content_type, data {
        "image/jpeg", <<0xFF, 0xD8, 0xFF, _:bytes>> ->
          Ok(Photo(content_type:, data:))
        "image/png", <<0x89, "PNG":utf8, _:bytes>> ->
          Ok(Photo(content_type:, data:))
        "image/webp", <<"RIFF":utf8, _:bytes-size(4), "WEBP":utf8, _:bytes>> ->
          Ok(Photo(content_type:, data:))
        _, _ -> Error(UnsupportedImage)
      }
  }
}

/// Create or replace the photo of an account.
pub fn save(
  database: pog.Connection,
  owner: Owner,
  id: uuid.Uuid,
  photo: Photo,
) -> Result(Nil, PhotoError) {
  let sql =
    "INSERT INTO " <> table(owner) <> " (owner_id, content_type, data)
     VALUES ($1::uuid, $2, decode($3, 'base64'))
     ON CONFLICT (owner_id) DO UPDATE SET
       content_type = EXCLUDED.content_type,
       data = EXCLUDED.data,
       updated_at = CURRENT_TIMESTAMP;"

  pog.query(sql)
  |> pog.parameter(pog.text(uuid.to_string(id)))
  |> pog.parameter(pog.text(photo.content_type))
  |> pog.parameter(pog.text(bit_array.base64_encode(photo.data, True)))
  |> pog.execute(database)
  |> result.map_error(DatabaseError)
  |> result.replace(Nil)
}

/// Fetch the photo of an account.
pub fn get(
  database: pog.Connection,
  owner: Owner,
  id: uuid.Uuid,
) -> Result(Photo, PhotoError) {
  let sql =
    "SELECT content_type, data FROM "
    <> table(owner)
    <> " WHERE owner_id = $1::uuid;"

  let decoder = {
    use content_type <- decode.field(0, decode.string)
    use data <- decode.field(1, decode.bit_array)
    decode.success(Photo(content_type:, data:))
  }

  use returned <- result.try(
    pog.query(sql)
    |> pog.parameter(pog.text(uuid.to_string(id)))
    |> pog.returning(decoder)
    |> pog.execute(database)
    |> result.map_error(DatabaseError),
  )

  list.first(returned.rows)
  |> result.replace_error(NotFound)
}

/// Remove the photo of an account. Removing a missing photo is not an error.
pub fn delete(
  database: pog.Connection,
  owner: Owner,
  id: uuid.Uuid,
) -> Result(Nil, PhotoError) {
  pog.query("DELETE FROM " <> table(owner) <> " WHERE owner_id = $1::uuid;")
  |> pog.parameter(pog.text(uuid.to_string(id)))
  |> pog.execute(database)
  |> result.map_error(DatabaseError)
  |> result.replace(Nil)
}

fn size_limit(owner: Owner) -> Int {
  case owner {
    StartupOwner | CompanyOwner | AdminOwner -> max_size
    StartupCover | CompanyCover -> max_cover_size
  }
}

/// Table names come only from this closed list, never from the request.
fn table(owner: Owner) -> String {
  case owner {
    StartupOwner -> "startup_photo"
    CompanyOwner -> "company_photo"
    AdminOwner -> "admin_photo"
    StartupCover -> "startup_cover"
    CompanyCover -> "company_cover"
  }
}
