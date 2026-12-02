-- remove a demand's budget, setting it to null
UPDATE
    demand
SET
    budget = NULL,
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
