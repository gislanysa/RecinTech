-- select admin id and credentials
SELECT
    admin_user.id,
    admin_user.password_hash
FROM
    public.admin_user
WHERE
    admin_user.email = $1::text;
