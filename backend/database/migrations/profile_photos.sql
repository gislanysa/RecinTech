-- Para bancos que ja existiam antes das fotos de perfil. Pode rodar mais de uma vez.

-- Fotos de perfil. Uma tabela por tipo de conta, para que apagar a conta
-- apague a foto junto.
CREATE TABLE IF NOT EXISTS startup_photo (
    owner_id uuid PRIMARY KEY REFERENCES startup (id) ON DELETE CASCADE,
    content_type text NOT NULL,
    data bytea NOT NULL,
    updated_at timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS company_photo (
    owner_id uuid PRIMARY KEY REFERENCES company (id) ON DELETE CASCADE,
    content_type text NOT NULL,
    data bytea NOT NULL,
    updated_at timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS admin_photo (
    owner_id uuid PRIMARY KEY REFERENCES admin_user (id) ON DELETE CASCADE,
    content_type text NOT NULL,
    data bytea NOT NULL,
    updated_at timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP
);
