-- select startup id and credentials
SELECT
    startup.id,
    startup.password_hash,
    startup.is_active
FROM
    public.startup
WHERE
    startup.email = $1::text;
