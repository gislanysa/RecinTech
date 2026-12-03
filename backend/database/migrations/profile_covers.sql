-- Para bancos que ja existiam antes das capas de perfil. Pode rodar mais de uma vez.

-- Capas de perfil (banner). Uma linha por conta: enviar outra substitui.
CREATE TABLE IF NOT EXISTS startup_cover (
    owner_id uuid PRIMARY KEY REFERENCES startup (id) ON DELETE CASCADE,
    content_type text NOT NULL,
    data bytea NOT NULL,
    updated_at timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS company_cover (
    owner_id uuid PRIMARY KEY REFERENCES company (id) ON DELETE CASCADE,
    content_type text NOT NULL,
    data bytea NOT NULL,
    updated_at timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP
);
