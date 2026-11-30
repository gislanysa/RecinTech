-- updates a demand's budget
UPDATE
    demand
SET
    budget = $2,
    updated_at = CURRENT_TIMESTAMP
WHERE
    demand.id = $1
RETURNING
    id,
    company_id,
    title,
    description,
    demand_status,
    budget,
    created_at,
    updated_at;
