-- find an admin by its ID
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
