-- register a new admin user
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
