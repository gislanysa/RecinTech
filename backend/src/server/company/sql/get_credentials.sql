-- select company id and credentials
SELECT
    company.id,
    company.password_hash,
    company.is_active
FROM
    public.company
WHERE
    company.email = $1::text;
