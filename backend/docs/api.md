# API

## GET /api/healthcheck

Check if the HTTP server is running correctly.

### Response Body

Empty.

### Status Codes

- 200: Successful

## GET /

Serve the HTML document for the client-side application. Any unknown
non-API route falls back to this document.

### Response Body

The application's HTML document.

### Status Codes

- 200: Successful

## POST /api/auth/login

Authenticate a startup or a company. On success, a signed `SESSION` cookie is
set on the response, lasting exactly one hour. The response body contains
startup or company data, depending on the session type.

### Request Body

```json
{
  "session": "startup",
  "email": "wibble@email.com",
  "password": "12345678"
}
```

- `session`: either `"startup"`, `"company"` or `"admin"`

### Response Body

The startup, company, or admin object for the authenticated account, e.g.:

```json
{
  "id": "01a058ae-057f-73e8-b2a0-50986559767b",
  "name": "Critic Level",
  "email": "critic@email.dev",
  "stage": "traction",
  "cnpj": "12345678901234",
  "description": "startup muito maneira",
  "city": "Recife",
  "state": "Pernambuco",
  "created_at": "2026-09-14T20:08:02.000Z",
  "updated_at": "2026-09-14T20:08:02.000Z",
  "is_active": true,
  "website": "criticlevel.dev"
}
```

### Status Codes

- 200: Successful
- 400: Invalid JSON, invalid email format or invalid session type
- 401: Wrong email or password

## POST /api/auth/logout

Deletes the session cookie stored in the user request.

### Status Codes

- 204: Successful
- 401: Missing cookie

## GET /api/auth/restore

Check for an active session token and restore it. On success, the server
sends startup or company data, depending on the session type. This route does
**not** refresh the session token duration.

Requires the `SESSION` cookie.

### Response Body

The startup or company object for the active session.

### Status Codes

- 200: Successful
- 401: Missing session cookie
- 404: Startup or Company not found

## GET /api/auth/refresh

Refresh the duration of the current session token.

Requires the `SESSION` cookie.

### Status Codes

- 204: Successful
- 401: Missing session cookie

## POST /api/startup

Register a new startup.

### Request Body

```json
{
  "name": "Recintech",
  "email": "recintech@email.com",
  "password": "12345678",
  "cnpj": "12345678901234",
  "stage": "traction",
  "description": "startup muito maneira",
  "city": "Recife",
  "state": "Pernambuco",
  "website": "recintech.dev"
}
```

- `stage`: either `"traction"` or `"scaling"`

### Response Body

```json
{
  "id": "01a058ae-057f-73e8-b2a0-50986559767b",
  "name": "Critic Level",
  "email": "critic@email.dev",
  "stage": "traction",
  "cnpj": "12345678901234",
  "description": "startup muito maneira",
  "city": "Recife",
  "state": "Pernambuco",
  "created_at": "2026-09-14T20:08:02.000Z",
  "updated_at": "2026-09-14T20:08:02.000Z",
  "is_active": true,
  "website": "criticlevel.dev"
}
```

### Status Codes

- 201: Successful
- 400: Invalid JSON or invalid data
- 409: Duplicated email or CNPJ

## PATCH /api/startup/:id

Update information about a startup. Missing fields and empty strings are
ignored.

### Path Parameters

- `id` (UUID, required)

### Request Body

```json
{
  "name": "Virada no Cafe",
  "email": "contact@viradanocafe.com",
  "stage": "scaling",
  "cnpj": "12345678901234",
  "description": "Inovacao periferica que transforma",
  "city": "Olinda",
  "state": "Pernambuco",
  "website": "https://viradanocafe.com"
}
```

- All fields are optional.
- `stage`: either `"traction"` or `"scaling"`.
- Empty strings are treated as missing fields.

### Response Body

```json
{
  "id": "01a058ae-057f-73e8-b2a0-50986559767b",
  "name": "Virada no Cafe",
  "email": "contact@viradanocafe.com",
  "stage": "scaling",
  "cnpj": "12345678901234",
  "description": "Inovacao periferica que transforma",
  "city": "Olinda",
  "state": "Pernambuco",
  "created_at": "2026-09-14T20:08:02.000Z",
  "updated_at": "2026-09-14T20:08:02.000Z",
  "is_active": true,
  "website": "https://viradanocafe.com"
}
```

### Status Codes

- 200: Successful
- 400: Invalid JSON, invalid UUID format or invalid field value
- 401: Not authenticated
- 403: Invalid session
- 404: Startup not found
- 409: Email or CNPJ already in use

## GET /api/startup/:id/lgpd

Fetch all LGPD (Lei Geral de Proteção de Dados) consent records for a startup,
ordered by policy version.

### Path Parameters

- `id` (UUID, required): the startup's ID.

### Response Body

```json
[
  {
    "type": "granted",
    "subject": {
      "type": "startup",
      "id": "01a058ae-057f-73e8-b2a0-50986559767b"
    },
    "updated_at": "2026-09-14T20:08:02.000Z",
    "version": 1
  },
  {
    "type": "revoked",
    "subject": {
      "type": "startup",
      "id": "01a058ae-057f-73e8-b2a0-50986559767b"
    },
    "updated_at": "2026-09-14T20:08:02.000Z",
    "version": 2
  }
]
```

### Status Codes

- 200: Successful
- 400: Invalid UUID format
- 500: Failed to fetch consent records

## POST /api/startup/:id/lgpd/:version

Grant LGPD (Lei Geral de Proteção de Dados) consent for a startup at a given
policy version. Once granted, the startup allows its data to be used as
described by that version of the privacy policy.

A Startup session is required.

### Path Parameters

- `id` (UUID, required): the startup's ID.
- `version` (int, required): the accepted policy version. Must be greater than
  zero.

### Response Body

```json
{
  "type": "granted",
  "subject": {
    "type": "startup",
    "id": "01a058ae-057f-73e8-b2a0-50986559767b"
  },
  "updated_at": "2026-09-14T20:08:02.000Z",
  "version": 1
}
```

### Status Codes

- 200: Successful
- 400: Invalid UUID format or invalid policy version
- 401: Not authenticated
- 403: Invalid session
- 404: Startup not found
- 500: Failed to update consent

## DELETE /api/startup/:id/lgpd/:version

Revoke LGPD (Lei Geral de Proteção de Dados) consent for a startup at a given
policy version. Once revoked, the startup no longer allows its data to be used
as described by that version of the privacy policy.

A Startup session is required.

### Path Parameters

- `id` (UUID, required): the startup's ID.
- `version` (int, required): the revoked policy version. Must be greater than
  zero.

### Response Body

```json
{
  "type": "revoked",
  "subject": {
    "type": "startup",
    "id": "01a058ae-057f-73e8-b2a0-50986559767b"
  },
  "updated_at": "2026-09-14T20:08:02.000Z",
  "version": 1
}
```

### Status Codes

- 200: Successful
- 400: Invalid UUID format or invalid policy version
- 401: Not authenticated
- 403: Invalid session
- 404: Startup not found
- 500: Failed to update consent

## GET /api/segment

Fetch a list of registered segments.

### Query Parameters

- `limit` (int, required)
- `offset` (int, required)

### Response Body

```json
[
  {
   "id": "01a058ae-057f-73e8-b2a0-50986559767b",
   "name": "Tech",
   "description": "Technology"
  },
  {
   "id": "01a0dbb3-153a-7b84-8c3d-631788972d4a",
   "name": "Biotech",
   "description": "Technology, but Bio"
  }
]
```

### Status Codes

- 200: Successful
- 400: Missing, invalid or incomplete query parameters

## GET /api/segment/:id

Fetch information about a segment.

### Path Parameters

- `id` (UUID, required)

### Response Body

```json
{
  "id": "01a058ae-057f-73e8-b2a0-50986559767b",
  "name": "Tech",
  "description": "Modern technology"
}
```

### Status Codes

- 200: Successful
- 400: Invalid UUID format
- 404: Segment not found

## GET /api/technology

Fetch a list of registered technologies.

### Query Parameters

- `limit` (int, required)
- `offset` (int, required)

### Response Body

```json
[
  {
    "id": "01a058ae-057f-73e8-b2a0-50986559767b",
    "name": "Gleam",
    "description": "A friendly language for building type-safe systems"
  },
  {
    "id": "01a0dbb3-153a-7b84-8c3d-631788972d4a",
    "name": "PostgreSQL",
    "description": "The world's most advanced open source database"
  }
]
```

### Status Codes

- 200: Successful
- 400: Missing, invalid or incomplete query parameters

## GET /api/technology/:id

Fetch information about a technology.

### Path Parameters

- `id` (UUID, required)

### Response Body

```json
{
  "id": "01a058ae-057f-73e8-b2a0-50986559767b",
  "name": "Gleam",
  "description": "A friendly language for building type-safe systems"
}
```

### Status Codes

- 200: Successful
- 400: Invalid UUID format
- 404: Technology not found

## GET /api/expertise

Fetch a list of registered expertises.

### Query Parameters

- `limit` (int, required)
- `offset` (int, required)

### Response Body

```json
[
  {
    "id": "01a058ae-057f-73e8-b2a0-50986559767b",
    "name": "Education",
    "description": "Teaching and learning"
  },
  {
    "id": "01a0dbb3-153a-7b84-8c3d-631788972d4a",
    "name": "Health",
    "description": "Medical stuff"
  }
]
```

### Status Codes

- 200: Successful
- 400: Missing, invalid or incomplete query parameters

## GET /api/expertise/:id

Fetch information about an expertise.

### Path Parameters

- `id` (UUID, required)

### Response Body

```json
{
  "id": "01a058ae-057f-73e8-b2a0-50986559767b",
  "name": "Education",
  "description": "Teaching and learning"
}
```

### Status Codes

- 200: Successful
- 400: Invalid UUID format
- 404: Expertise not found

## GET /api/service

Fetch a list of registered services.

### Query Parameters

- `limit` (int, required)
- `offset` (int, required)

### Response Body

```json
[
  {
    "id": "01a058ae-057f-73e8-b2a0-50986559767b",
    "name": "Web development",
    "description": "Websites and http servers"
  },
  {
    "id": "01a0dbb3-153a-7b84-8c3d-631788972d4a",
    "name": "UI/UX",
    "description": "user experience"
  }
]
```

### Status Codes

- 200: Successful
- 400: Missing, invalid or incomplete query parameters

## GET /api/service/:id

Fetch information about a service.

### Path Parameters

- `id` (UUID, required)

### Response Body

```json
{
  "id": "01a058ae-057f-73e8-b2a0-50986559767b",
  "name": "Web development",
  "description": "Websites and http servers"
}
```

### Status Codes

- 200: Successful
- 400: Invalid UUID format
- 404: Service not found

## GET /api/startup

Fetch a list of registered startups.

### Query Parameters

- `limit` (int, required)
- `offset` (int, required)

### Response Body

```json
[
  {
    "id": "01a058ae-057f-73e8-b2a0-50986559767b",
    "name": "Critic Level",
    "email": "wibble@email.com",
    "stage": "traction",
    "cnpj": "12345678901234",
    "description": "startup muito maneira",
    "city": "Recife",
    "state": "Pernambuco",
    "created_at": "2026-09-14T20:08:02.000Z",
  "updated_at": "2026-09-14T20:08:02.000Z",
    "is_active": true,
    "website": "wibble.com"
  },
  {
    "id": "01a0dbb3-153a-7b84-8c3d-631788972d4a",
    "name": "Virada no Cafe",
    "email": "wobble@email.com",
    "stage": "scaling",
    "cnpj": "12345678901234",
    "description": "bem legal",
    "city": "Recife",
    "state": "Pernambuco",
    "created_at": "2025-09-14T20:08:02.000Z",
  "updated_at": "2026-09-14T20:08:02.000Z",
    "is_active": true,
    "website": "wobble.com"
  }
]
```

### Status Codes

- 200: Successful
- 400: Missing, invalid or incomplete query parameters

## GET /api/startup/:id

Fetch information about a startup.

### Path Parameters

- `id` (UUID, required)

### Response Body

```json
{
  "id": "01a058ae-057f-73e8-b2a0-50986559767b",
  "name": "Critic Level",
  "email": "critic@email.dev",
  "stage": "traction",
  "cnpj": "12345678901234",
  "description": "startup muito maneira",
  "city": "Recife",
  "state": "Pernambuco",
  "created_at": "2026-09-14T20:08:02.000Z",
  "updated_at": "2026-09-14T20:08:02.000Z",
  "is_active": true,
  "website": "criticlevel.dev"
}
```

### Status Codes

- 200: Successful
- 400: Invalid UUID format
- 404: Startup not found

## GET /api/startup/:id/canvas

Fetch a startup's Business Model Canvas.

Returns a canvas with every block set to an empty string if the startup has not
saved one yet.

A session is required.

### Path Parameters

- `id` (UUID, required): the startup's ID.

### Response Body

```json
{
  "customer_segments": "Pequenas e médias empresas",
  "value_proposition": "Reduzir custos operacionais com automação",
  "channels": "Site, vendas diretas e parceiros",
  "customer_relationships": "Suporte dedicado e onboarding",
  "revenue_streams": "Assinatura mensal e implantação",
  "key_resources": "Equipe de engenharia e infraestrutura em nuvem",
  "key_activities": "Desenvolvimento, suporte e vendas",
  "key_partnerships": "Provedores de nuvem e consultorias",
  "cost_structure": "Folha de pagamento, nuvem e marketing"
}
```

### Status Codes

- 200: Successful
- 400: Invalid UUID format
- 401: Not authenticated
- 404: Startup not found

## PUT /api/startup/:id/canvas

Create or replace a startup's Business Model Canvas.

Every block is written as given, so an empty string clears a block instead of
keeping its previous value.

A Startup session is required, and it must belong to the startup identified by
`id`.

### Path Parameters

- `id` (UUID, required): the startup's ID.

### Request Body

```json
{
  "customer_segments": "Pequenas e médias empresas",
  "value_proposition": "Reduzir custos operacionais com automação",
  "channels": "Site, vendas diretas e parceiros",
  "customer_relationships": "Suporte dedicado e onboarding",
  "revenue_streams": "Assinatura mensal e implantação",
  "key_resources": "Equipe de engenharia e infraestrutura em nuvem",
  "key_activities": "Desenvolvimento, suporte e vendas",
  "key_partnerships": "Provedores de nuvem e consultorias",
  "cost_structure": "Folha de pagamento, nuvem e marketing"
}
```

- All nine blocks are required.

### Response Body

The saved canvas, in the same shape as the request body:

```json
{
  "customer_segments": "Pequenas e médias empresas",
  "value_proposition": "Reduzir custos operacionais com automação",
  "channels": "Site, vendas diretas e parceiros",
  "customer_relationships": "Suporte dedicado e onboarding",
  "revenue_streams": "Assinatura mensal e implantação",
  "key_resources": "Equipe de engenharia e infraestrutura em nuvem",
  "key_activities": "Desenvolvimento, suporte e vendas",
  "key_partnerships": "Provedores de nuvem e consultorias",
  "cost_structure": "Folha de pagamento, nuvem e marketing"
}
```

### Status Codes

- 200: Successful
- 400: Invalid JSON, invalid UUID format or missing block
- 401: Not authenticated
- 403: Invalid session
- 404: Startup not found

## POST /api/startup/:id/application

Apply to an open demand. A startup can have at most one application per demand.

A Startup session is required, and it must belong to the startup identified by
`id`.

### Path Parameters

- `id` (UUID, required): the startup's ID.

### Request Body

```json
{
  "demand": "01a173cb-9533-7ebd-87a0-590965ef3653"
}
```

### Response Body

```json
{
  "demand": "01a173cb-9533-7ebd-87a0-590965ef3653",
  "startup": "01a173cb-9533-7eb5-9522-9686fef4f2a4",
  "status": "pending",
  "created_at": "2026-09-14T20:08:02.000Z",
  "updated_at": "2026-09-14T20:08:02.000Z"
}
```

- `status`: one of `"pending"`, `"accepted"` or `"declined"`.

### Status Codes

- 201: Successful
- 400: Invalid JSON, invalid UUID format, or demand is not open
- 401: Not authenticated
- 403: Invalid session
- 404: Demand not found
- 409: The startup already applied to the demand

## DELETE /api/startup/:id/application/:demand_id

Withdraw a pending application from a demand. The application is deleted, so
the startup can apply to the same demand again later.

A Startup session is required, and it must belong to the startup identified by
`id`.

### Path Parameters

- `id` (UUID, required): the startup's ID.
- `demand_id` (UUID, required): the demand's ID.

### Response Body

The withdrawn application:

```json
{
  "demand": "01a173cb-9533-7ebd-87a0-590965ef3653",
  "startup": "01a173cb-9533-7eb5-9522-9686fef4f2a4",
  "status": "pending",
  "created_at": "2026-09-14T20:08:02.000Z",
  "updated_at": "2026-09-14T20:08:02.000Z"
}
```

### Status Codes

- 200: Successful
- 400: Invalid UUID format
- 401: Not authenticated
- 403: Invalid session
- 404: No pending application exists for the demand

## GET /api/startup/:id/segment

Fetch all segments that a startup is assigned to.

### Path Parameters

- `id` (UUID, required)

### Response Body

```json
[
  {
    "id": "01a058ae-057f-73e8-b2a0-50986559767b",
    "name": "Tech",
    "description": ""
  },
  {
    "id": "01a0dbb3-153a-7b84-8c3d-631788972d4a",
    "name": "Biotech",
    "description": ""
  }
]
```

### Status Codes

- 200: Successful
- 400: Invalid UUID format

## POST /api/startup/:id/segment

Assign a segment to a startup.

### Path Parameters

- `id` (UUID, required)

### Request Body

```json
{
  "segment": "01a058ae-057f-73e8-b2a0-50986559767b"
}
```

### Response Body

```json
{
  "id": "01a058ae-057f-73e8-b2a0-50986559767b",
  "name": "Tech",
  "description": "Technology-related stuff"
}
```

### Status Codes

- 201: Successful
- 400: Invalid JSON or invalid UUID
- 404: Startup or Segment not found
- 409: Already assigned

## DELETE /api/startup/:id/segment/:segment_id

Unassign a segment from a startup.

### Path Parameters

- `id` (UUID, required)
- `segment_id` (UUID, required)

### Response Body

```json
{
  "id": "01a058ae-057f-73e8-b2a0-50986559767b",
  "name": "Tech",
  "description": "Technology-related stuff"
}
```

### Status Codes

- 200: Successful
- 400: Invalid UUID format
- 404: Segment is not assigned to the startup

## GET /api/startup/:id/service

Fetch all services that a startup is assigned to.

### Path Parameters

- `id` (UUID, required)

### Response Body

```json
[
  {
    "id": "01a058ae-057f-73e8-b2a0-50986559767b",
    "name": "UI/UX",
    "description": "user experience"
  },
  {
    "id": "01a0dbb3-153a-7b84-8c3d-631788972d4a",
    "name": "Web development",
    "description": "Websites and http servers"
  }
]
```

### Status Codes

- 200: Successful
- 400: Invalid UUID format

## POST /api/startup/:id/service

Assign a service to a startup.

### Path Parameters

- `id` (UUID, required)

### Request Body

```json
{
  "service": "01a058ae-057f-73e8-b2a0-50986559767b"
}
```

### Response Body

```json
{
  "id": "01a058ae-057f-73e8-b2a0-50986559767b",
  "name": "UI/UX",
  "description": "user experience"
}
```

### Status Codes

- 201: Successful
- 400: Invalid JSON or invalid UUID
- 404: Startup or Service not found
- 409: Already assigned

## DELETE /api/startup/:id/service/:service_id

Unassign a service from a startup.

### Path Parameters

- `id` (UUID, required)
- `service_id` (UUID, required)

### Response Body

```json
{
  "id": "01a058ae-057f-73e8-b2a0-50986559767b",
  "name": "UI/UX",
  "description": "user experience"
}
```

### Status Codes

- 200: Successful
- 400: Invalid UUID format
- 404: Service is not assigned to the startup

## GET /api/startup/:id/expertise

Fetch all expertises that a startup is assigned to.

### Path Parameters

- `id` (UUID, required)

### Response Body

```json
[
  {
    "id": "01a058ae-057f-73e8-b2a0-50986559767b",
    "name": "Education",
    "description": ""
  },
  {
    "id": "01a0dbb3-153a-7b84-8c3d-631788972d4a",
    "name": "Health",
    "description": "Medical stuff"
  }
]
```

### Status Codes

- 200: Successful
- 400: Invalid UUID format

## POST /api/startup/:id/expertise

Assign an expertise to a startup.

### Path Parameters

- `id` (UUID, required)

### Request Body

```json
{
  "expertise": "01a058ae-057f-73e8-b2a0-50986559767b"
}
```

### Response Body

```json
{
  "id": "01a058ae-057f-73e8-b2a0-50986559767b",
  "name": "Education",
  "description": "May it be free and for everyone"
}
```

### Status Codes

- 201: Successful
- 400: Invalid JSON or invalid UUID
- 404: Startup or Expertise not found
- 409: Already assigned

## DELETE /api/startup/:id/expertise/:expertise_id

Unassign an expertise from a startup.

### Path Parameters

- `id` (UUID, required)
- `expertise_id` (UUID, required)

### Response Body

```json
{
  "id": "01a058ae-057f-73e8-b2a0-50986559767b",
  "name": "Education",
  "description": "May it be free and for everyone"
}
```

### Status Codes

- 200: Successful
- 400: Invalid UUID format
- 404: Expertise is not assigned to the startup

## GET /api/startup/:id/technology

Fetch all technologies that a startup is assigned to.

### Path Parameters

- `id` (UUID, required)

### Response Body

```json
[
  {
    "id": "01a058ae-057f-73e8-b2a0-50986559767b",
    "name": "Javascript",
    "description": "dont"
  },
  {
    "id": "01a0dbb3-153a-7b84-8c3d-631788972d4a",
    "name": "Python",
    "description": "Please dont"
  }
]
```

### Status Codes

- 200: Successful
- 400: Invalid UUID format

## POST /api/startup/:id/technology

Assign a technology to a startup.

### Path Parameters

- `id` (UUID, required)

### Request Body

```json
{
  "technology": "01a058ae-057f-73e8-b2a0-50986559767b"
}
```

### Response Body

```json
{
  "id": "01a058ae-057f-73e8-b2a0-50986559767b",
  "name": "Javascript",
  "description": "dont"
}
```

### Status Codes

- 201: Successful
- 400: Invalid JSON or invalid UUID
- 404: Startup or Technology not found
- 409: Already assigned

## DELETE /api/startup/:id/technology/:technology_id

Unassign a technology from a startup.

### Path Parameters

- `id` (UUID, required)
- `technology_id` (UUID, required)

### Response Body

```json
{
  "id": "01a058ae-057f-73e8-b2a0-50986559767b",
  "name": "Javascript",
  "description": "dont"
}
```

### Status Codes

- 200: Successful
- 400: Invalid UUID format
- 404: Technology is not assigned to the startup

## POST /api/company

Register a new company.

### Request Body

```json
{
  "name": "Porto Digital",
  "size": "micro",
  "email": "porto@email.com",
  "password": "12345678",
  "cnpj": "12345678901234",
  "city": "Recife",
  "state": "Pernambuco",
  "website": "https://portodigital.org"
}
```

- `size`: one of `"micro"`, `"small"`, `"medium"` or `"big"`

### Response Body

```json
{
  "id": "01a058ae-057f-73e8-b2a0-50986559767b",
  "name": "Porto Digital",
  "email": "porto@email.com",
  "size": "micro",
  "cnpj": "12345678901234",
  "city": "Recife",
  "state": "Pernambuco",
  "created_at": "2026-09-14T20:08:02.000Z",
  "updated_at": "2026-09-14T20:08:02.000Z",
  "is_active": true,
  "website": "https://portodigital.org"
}
```

### Status Codes

- 201: Successful
- 400: Invalid JSON or invalid data
- 409: Duplicated email or CNPJ

## GET /api/company/:id

Fetch information about a company.

### Path Parameters

- `id` (UUID, required)

### Response Body

```json
{
  "id": "01a058ae-057f-73e8-b2a0-50986559767b",
  "name": "Porto Digital",
  "email": "porto@email.com",
  "size": "micro",
  "cnpj": "12345678901234",
  "city": "Recife",
  "state": "Pernambuco",
  "created_at": "2026-09-14T20:08:02.000Z",
  "updated_at": "2026-09-14T20:08:02.000Z",
  "is_active": true,
  "website": "https://portodigital.org"
}
```

### Status Codes

- 200: Successful
- 400: Invalid UUID format
- 404: Company not found

## PATCH /api/company/:id

Update information about a company. Missing fields and empty strings are
ignored.

### Path Parameters

- `id` (UUID, required)

### Request Body

```json
{
  "name": "Porto Digital",
  "email": "porto@email.com",
  "size": "medium",
  "cnpj": "12345678901234",
  "city": "Recife",
  "state": "Pernambuco",
  "website": "https://portodigital.org"
}
```

- All fields are optional.
- `size`: one of `"micro"`, `"small"`, `"medium"` or `"big"`.
- Empty strings are treated as missing fields.

### Response Body

```json
{
  "id": "01a058ae-057f-73e8-b2a0-50986559767b",
  "name": "Porto Digital",
  "email": "porto@email.com",
  "size": "medium",
  "cnpj": "12345678901234",
  "city": "Recife",
  "state": "Pernambuco",
  "created_at": "2026-09-14T20:08:02.000Z",
  "updated_at": "2026-09-14T20:08:02.000Z",
  "is_active": true,
  "website": "https://portodigital.org"
}
```

### Status Codes

- 200: Successful
- 400: Invalid JSON, invalid UUID format or invalid field value
- 401: Not authenticated
- 403: Invalid session
- 404: Company not found
- 409: Email or CNPJ already in use

## GET /api/company/:id/lgpd

Fetch all LGPD (Lei Geral de Proteção de Dados) consent records for a company,
ordered by policy version.

### Path Parameters

- `id` (UUID, required): the company's ID.

### Response Body

```json
[
  {
    "type": "granted",
    "subject": {
      "type": "company",
      "id": "01a058ae-057f-73e8-b2a0-50986559767b"
    },
    "updated_at": "2026-09-14T20:08:02.000Z",
    "version": 1
  },
  {
    "type": "revoked",
    "subject": {
      "type": "company",
      "id": "01a058ae-057f-73e8-b2a0-50986559767b"
    },
    "updated_at": "2026-09-14T20:08:02.000Z",
    "version": 2
  }
]
```

### Status Codes

- 200: Successful
- 400: Invalid UUID format
- 500: Failed to fetch consent records

## POST /api/company/:id/lgpd/:version

Grant LGPD (Lei Geral de Proteção de Dados) consent for a company at a given
policy version. Once granted, the company allows its data to be used as
described by that version of the privacy policy.

A Company session is required.

### Path Parameters

- `id` (UUID, required): the company's ID.
- `version` (int, required): the accepted policy version. Must be greater than
  zero.

### Response Body

```json
{
  "type": "granted",
  "subject": {
    "type": "company",
    "id": "01a058ae-057f-73e8-b2a0-50986559767b"
  },
  "updated_at": "2026-09-14T20:08:02.000Z",
  "version": 1
}
```

### Status Codes

- 200: Successful
- 400: Invalid UUID format or invalid policy version
- 401: Not authenticated
- 403: Invalid session
- 404: Company not found
- 500: Failed to update consent

## DELETE /api/company/:id/lgpd/:version

Revoke LGPD (Lei Geral de Proteção de Dados) consent for a company at a given
policy version. Once revoked, the company no longer allows its data to be used
as described by that version of the privacy policy.

A Company session is required.

### Path Parameters

- `id` (UUID, required): the company's ID.
- `version` (int, required): the revoked policy version. Must be greater than
  zero.

### Response Body

```json
{
  "type": "revoked",
  "subject": {
    "type": "company",
    "id": "01a058ae-057f-73e8-b2a0-50986559767b"
  },
  "updated_at": "2026-09-14T20:08:02.000Z",
  "version": 1
}
```

### Status Codes

- 200: Successful
- 400: Invalid UUID format or invalid policy version
- 401: Not authenticated
- 403: Invalid session
- 404: Company not found
- 500: Failed to update consent

## GET /api/company/:id/demand

Fetch all demands assigned to a company.

### Path Parameters

- `id` (UUID, required)

### Query Parameters

- `limit` (int, required)
- `offset` (int, required)

### Response Body

```json
[
  {
    "id": "01a173cb-9533-7ebd-87a0-590965ef3653",
    "company_id": "01a173cb-9533-7eb5-9522-9686fef4f2a4",
    "title": "Need more gleam projects",
    "description": "A lot more of them",
    "status": "open",
    "budget": 50000.0,
    "created_at": "2026-09-14T20:08:02.000Z",
    "updated_at": "2026-09-14T20:08:02.000Z"
  }
]
```

- `status`: one of `"open"`, `"closed"` or `"canceled"`
- `budget`: the demand's budget as a number, or `null` if none was set.

### Status Codes

- 200: Successful
- 400: Invalid UUID, or missing, invalid or incomplete query parameters

## POST /api/company/:id/demand

Register a new demand for a company. Segments, services, expertises and
technologies can be assigned to the demand in the same request.

### Path Parameters

- `id` (UUID, required): the company's ID.

### Request Body

```json
{
  "title": "Need more gleam projects",
  "description": "A lot more of them",
  "status": "open",
  "budget": 50000.0,
  "segments": ["01a058ae-057f-73e8-b2a0-50986559767b"],
  "services": ["01a0dbb3-153a-7b84-8c3d-631788972d4a"],
  "expertises": ["01a173cb-9533-7ebd-87a0-590965ef3653"],
  "technologies": ["01a173cb-9533-7eb5-9522-9686fef4f2a4"]
}
```

- `status`: one of `"open"`, `"closed"` or `"canceled"`
- `budget`: the demand's budget as a number, or `null` for no budget. The
  field is required, but its value may be `null`.
- `segments`, `services`, `expertises` and `technologies`: lists of UUIDs.
  The lists may be empty, but all four fields are required.

### Response Body

```json
{
  "demand": {
    "id": "01a173cb-9533-7ebd-87a0-590965ef3653",
    "company_id": "01a173cb-9533-7eb5-9522-9686fef4f2a4",
    "title": "Need more gleam projects",
    "description": "A lot more of them",
    "status": "open",
    "budget": 50000.0,
    "created_at": "2025-09-14T20:08:02.000Z",
    "updated_at": "2025-09-14T20:08:02.000Z"
  },
  "expertises": [
    {
      "id": "01a173cb-9533-7ebd-87a0-590965ef3653",
      "name": "Education",
      "description": "Teaching and learning"
    }
  ],
  "segments": [
    {
      "id": "01a058ae-057f-73e8-b2a0-50986559767b",
      "name": "Tech",
      "description": "Technology"
    }
  ],
  "services": [
    {
      "id": "01a0dbb3-153a-7b84-8c3d-631788972d4a",
      "name": "Web development",
      "description": "Websites and http servers"
    }
  ],
  "technologies": [
    {
      "id": "01a173cb-9533-7eb5-9522-9686fef4f2a4",
      "name": "Gleam",
      "description": "A friendly language for building type-safe systems"
    }
  ]
}
```

### Status Codes

- 201: Successful
- 400: Invalid JSON or invalid UUID
- 401: Not authenticated
- 403: Invalid session
- 404: Company or assigned entity not found
- 409: An entity is already assigned to the demand

## GET /api/company/demand/browse

Browse all open demands. Only demands whose status is `open` are returned,
newest first. Closed and canceled demands are never included.

This route does not require authentication.

### Query Parameters

- `limit` (int, required): the maximum number of demands to return.
- `offset` (int, required): the number of demands to skip.
- `status` (string, required): must be `"open"`.

### Response Body

```json
[
  {
    "id": "01a173cb-9533-7ebd-87a0-590965ef3653",
    "company_id": "01a173cb-9533-7eb5-9522-9686fef4f2a4",
    "title": "Need more gleam projects",
    "description": "A lot more of them",
    "status": "open",
    "budget": 50000.0,
    "created_at": "2025-09-14T20:08:02.000Z",
    "updated_at": "2025-09-14T20:08:02.000Z"
  }
]
```

- `budget`: the demand's budget as a number, or `null` if none was set.

An empty array is returned when there are no open demands.

### Status Codes

- 200: Successful
- 400: Missing, invalid or incomplete query parameters, or `status` is not
  `"open"`

## GET /api/company/demand/:id

Fetch information about a demand.

### Path Parameters

- `id` (UUID, required)

### Response Body

```json
{
  "id": "01a173cb-9533-7ebd-87a0-590965ef3653",
  "company_id": "01a173cb-9533-7eb5-9522-9686fef4f2a4",
  "title": "Need more gleam projects",
  "description": "A lot more of them",
  "status": "open",
  "budget": 50000.0,
  "created_at": "2025-09-14T20:08:02.000Z",
  "updated_at": "2025-09-14T20:08:02.000Z"
}
```

- `status`: one of `"open"`, `"closed"` or `"canceled"`
- `budget`: the demand's budget as a number, or `null` if none was set.

### Status Codes

- 200: Successful
- 400: Invalid UUID format
- 404: Demand not found

## PATCH /api/company/demand/:id

Update information about a demand. Missing fields and empty strings are
ignored.

### Path Parameters

- `id` (UUID, required)

### Request Body

```json
{
  "title": "new title",
  "description": "new description",
  "budget": 50000.0
}
```

- `title` and `description` are optional strings.
- `budget` is an optional number. Omit it, or send `0`, to keep the current
  budget.

### Response Body

```json
{
  "id": "01a173cb-9533-7ebd-87a0-590965ef3653",
  "company_id": "01a173cb-9533-7eb5-9522-9686fef4f2a4",
  "title": "new title",
  "description": "new description",
  "status": "open",
  "budget": 50000.0,
  "created_at": "2025-09-14T20:08:02.000Z",
  "updated_at": "2025-09-14T20:08:02.000Z"
}
```

### Status Codes

- 200: Successful
- 400: Invalid JSON or invalid UUID format
- 401: Not authenticated
- 403: Invalid session, or the demand belongs to another company
- 404: Demand not found

## PATCH /api/company/demand/:id/budget

Update a demand's budget.

A Company session is required, and the demand must belong to the company
identified by the session.

### Path Parameters

- `id` (UUID, required): the demand's ID.

### Request Body

```json
{
  "budget": 27000.0
}
```

- `budget`: a non-negative number. Sending `0` removes the demand's budget.

### Response Body

```json
{
  "id": "01a173cb-9533-7ebd-87a0-590965ef3653",
  "company_id": "01a173cb-9533-7eb5-9522-9686fef4f2a4",
  "title": "Need more gleam developers",
  "description": "A lot more of them",
  "status": "open",
  "budget": 27000.0,
  "created_at": "2025-09-14T20:08:02.000Z",
  "updated_at": "2025-10-17T20:08:02.000Z"
}
```

- `budget`: the demand's budget as a number, or `null` if none was set.

### Status Codes

- 200: Successful
- 400: Invalid JSON, invalid UUID format, or invalid budget
- 401: Not authenticated
- 403: Invalid session, or the demand belongs to another company
- 404: Demand not found

## DELETE /api/company/demand/:id/budget

Remove a demand's budget, setting it to `null`.

A Company session is required, and the demand must belong to the company
identified by the session.

### Path Parameters

- `id` (UUID, required): the demand's ID.

### Response Body

```json
{
  "id": "01a173cb-9533-7ebd-87a0-590965ef3653",
  "company_id": "01a173cb-9533-7eb5-9522-9686fef4f2a4",
  "title": "Need more gleam developers",
  "description": "A lot more of them",
  "status": "open",
  "budget": null,
  "created_at": "2025-09-14T20:08:02.000Z",
  "updated_at": "2025-10-17T20:08:02.000Z"
}
```

### Status Codes

- 200: Successful
- 400: Invalid UUID format
- 401: Not authenticated
- 403: Invalid session, or the demand belongs to another company
- 404: Demand not found

## DELETE /api/company/demand/:id

Delete a registered demand.

### Path Parameters

- `id` (UUID, required)

### Response Body

```json
{
  "id": "01a173cb-9533-7ebd-87a0-590965ef3653",
  "company_id": "01a173cb-9533-7eb5-9522-9686fef4f2a4",
  "title": "Need more gleam projects",
  "description": "A lot more of them",
  "status": "open",
  "budget": 50000.0,
  "created_at": "2025-09-14T20:08:02.000Z",
  "updated_at": "2025-09-14T20:08:02.000Z"
}
```

### Status Codes

- 200: Successful
- 400: Invalid UUID format
- 404: Demand not found

## GET /api/company/demand/:id/application

Fetch all applications to a demand.

A Company session is required, and the demand must belong to the company
identified by the session.

Applications are returned in every status and are not ordered, so clients
should not rely on a particular order.

### Path Parameters

- `id` (UUID, required): the demand's ID.

### Response Body

```json
[
  {
    "demand": "01a173cb-9533-7ebd-87a0-590965ef3653",
    "startup": "01a173cb-9533-7eb5-9522-9686fef4f2a4",
    "status": "pending",
    "created_at": "2026-09-14T20:08:02.000Z",
    "updated_at": "2026-09-14T20:08:02.000Z"
  }
]
```

- `status`: one of `"pending"`, `"accepted"` or `"declined"`.
- An empty array is returned when the demand has no applications.

### Status Codes

- 200: Successful
- 400: Invalid UUID format
- 401: Not authenticated
- 403: Invalid session, or the demand belongs to another company
- 404: Demand not found

## PATCH /api/company/demand/:id/application/:startup_id

Accept or decline a startup's application to a demand.

A Company session is required, and the demand must belong to the company
identified by the session. The application is set to the requested status
regardless of its previous status, so a decision can be reversed by sending the
opposite status.

### Path Parameters

- `id` (UUID, required): the demand's ID.
- `startup_id` (UUID, required): the startup's ID.

### Request Body

```json
{
  "status": "accepted"
}
```

- `status`: either `"accepted"` or `"declined"`.

### Response Body

```json
{
  "demand": "01a173cb-9533-7ebd-87a0-590965ef3653",
  "startup": "01a173cb-9533-7eb5-9522-9686fef4f2a4",
  "status": "accepted",
  "created_at": "2026-09-14T20:08:02.000Z",
  "updated_at": "2026-09-15T20:08:02.000Z"
}
```

### Status Codes

- 200: Successful
- 400: Invalid JSON, invalid UUID format, or invalid status
- 401: Not authenticated
- 403: Invalid session, or the demand belongs to another company
- 404: Demand or application not found

## GET /api/company/demand/:id/segment

Fetch all segments that a company's demand is assigned to.

### Path Parameters

- `id` (UUID, required)

### Response Body

```json
[
  {
    "id": "01a058ae-057f-73e8-b2a0-50986559767b",
    "name": "Tech",
    "description": "Technology"
  },
  {
    "id": "01a0dbb3-153a-7b84-8c3d-631788972d4a",
    "name": "Biotech",
    "description": "Technology, but Bio"
  }
]
```

### Status Codes

- 200: Successful
- 400: Invalid UUID format

## POST /api/company/demand/:id/segment

Assign a segment to a company's demand.

### Path Parameters

- `id` (UUID, required)

### Request Body

```json
{
  "segment": "01a058ae-057f-73e8-b2a0-50986559767b"
}
```

### Response Body

```json
{
  "id": "01a058ae-057f-73e8-b2a0-50986559767b",
  "name": "Tech",
  "description": "Technology-related stuff"
}
```

### Status Codes

- 201: Successful
- 400: Invalid JSON or invalid UUID
- 401: Not authenticated
- 403: Invalid session, or the demand belongs to another company
- 404: Demand or Segment not found
- 409: Already assigned

## DELETE /api/company/demand/:id/segment/:segment_id

Unassign a segment from a company's demand.

### Path Parameters

- `id` (UUID, required)
- `segment_id` (UUID, required)

### Response Body

```json
{
  "id": "01a058ae-057f-73e8-b2a0-50986559767b",
  "name": "Tech",
  "description": "Technology-related stuff"
}
```

### Status Codes

- 200: Successful
- 400: Invalid UUID format
- 401: Not authenticated
- 403: Invalid session, or the demand belongs to another company
- 404: Segment is not assigned to the demand

## GET /api/company/demand/:id/service

Fetch all services that a company's demand is assigned to.

### Path Parameters

- `id` (UUID, required)

### Response Body

```json
[
  {
    "id": "01a058ae-057f-73e8-b2a0-50986559767b",
    "name": "UI/UX",
    "description": "user experience"
  },
  {
    "id": "01a0dbb3-153a-7b84-8c3d-631788972d4a",
    "name": "Web development",
    "description": "Websites and http servers"
  }
]
```

### Status Codes

- 200: Successful
- 400: Invalid UUID format

## POST /api/company/demand/:id/service

Assign a service to a company's demand.

### Path Parameters

- `id` (UUID, required)

### Request Body

```json
{
  "service": "01a058ae-057f-73e8-b2a0-50986559767b"
}
```

### Response Body

```json
{
  "id": "01a058ae-057f-73e8-b2a0-50986559767b",
  "name": "UI/UX",
  "description": "user experience"
}
```

### Status Codes

- 201: Successful
- 400: Invalid JSON or invalid UUID
- 401: Not authenticated
- 403: Invalid session, or the demand belongs to another company
- 404: Demand or Service not found
- 409: Already assigned

## DELETE /api/company/demand/:id/service/:service_id

Unassign a service from a company's demand.

### Path Parameters

- `id` (UUID, required)
- `service_id` (UUID, required)

### Response Body

```json
{
  "id": "01a058ae-057f-73e8-b2a0-50986559767b",
  "name": "UI/UX",
  "description": "user experience"
}
```

### Status Codes

- 200: Successful
- 400: Invalid UUID format
- 401: Not authenticated
- 403: Invalid session, or the demand belongs to another company
- 404: Service is not assigned to the demand

## GET /api/company/demand/:id/technology

Fetch all technologies that a company's demand is assigned to.

### Path Parameters

- `id` (UUID, required)

### Response Body

```json
[
  {
    "id": "01a058ae-057f-73e8-b2a0-50986559767b",
    "name": "Gleam",
    "description": "A friendly language for building type-safe systems"
  },
  {
    "id": "01a0dbb3-153a-7b84-8c3d-631788972d4a",
    "name": "PostgreSQL",
    "description": "The world's most advanced open source database"
  }
]
```

### Status Codes

- 200: Successful
- 400: Invalid UUID format

## POST /api/company/demand/:id/technology

Assign a technology to a company's demand.

### Path Parameters

- `id` (UUID, required)

### Request Body

```json
{
  "technology": "01a058ae-057f-73e8-b2a0-50986559767b"
}
```

### Response Body

```json
{
  "id": "01a058ae-057f-73e8-b2a0-50986559767b",
  "name": "Gleam",
  "description": "A friendly language for building type-safe systems"
}
```

### Status Codes

- 201: Successful
- 400: Invalid JSON or invalid UUID
- 401: Not authenticated
- 403: Invalid session, or the demand belongs to another company
- 404: Demand or Technology not found
- 409: Already assigned

## DELETE /api/company/demand/:id/technology/:technology_id

Unassign a technology from a company's demand.

### Path Parameters

- `id` (UUID, required)
- `technology_id` (UUID, required)

### Response Body

```json
{
  "id": "01a058ae-057f-73e8-b2a0-50986559767b",
  "name": "Gleam",
  "description": "A friendly language for building type-safe systems"
}
```

### Status Codes

- 200: Successful
- 400: Invalid UUID format
- 401: Not authenticated
- 403: Invalid session, or the demand belongs to another company
- 404: Technology is not assigned to the demand

## GET /api/company/demand/:id/expertise

Fetch all expertises that a company's demand is assigned to.

### Path Parameters

- `id` (UUID, required)

### Response Body

```json
[
  {
    "id": "01a058ae-057f-73e8-b2a0-50986559767b",
    "name": "Education",
    "description": "Teaching and learning"
  },
  {
    "id": "01a0dbb3-153a-7b84-8c3d-631788972d4a",
    "name": "Health",
    "description": "Medical stuff"
  }
]
```

### Status Codes

- 200: Successful
- 400: Invalid UUID format

## POST /api/company/demand/:id/expertise

Assign an expertise to a company's demand.

### Path Parameters

- `id` (UUID, required)

### Request Body

```json
{
  "expertise": "01a058ae-057f-73e8-b2a0-50986559767b"
}
```

### Response Body

```json
{
  "id": "01a058ae-057f-73e8-b2a0-50986559767b",
  "name": "Education",
  "description": "May it be free and for everyone"
}
```

### Status Codes

- 201: Successful
- 400: Invalid JSON or invalid UUID
- 401: Not authenticated
- 403: Invalid session, or the demand belongs to another company
- 404: Demand or Expertise not found
- 409: Already assigned

## DELETE /api/company/demand/:id/expertise/:expertise_id

Unassign an expertise from a company's demand.

### Path Parameters

- `id` (UUID, required)
- `expertise_id` (UUID, required)

### Response Body

```json
{
  "id": "01a058ae-057f-73e8-b2a0-50986559767b",
  "name": "Education",
  "description": "May it be free and for everyone"
}
```

### Status Codes

- 200: Successful
- 400: Invalid UUID format
- 401: Not authenticated
- 403: Invalid session, or the demand belongs to another company
- 404: Expertise is not assigned to the demand

## POST /api/company/:id/connection

Request a connection with a startup. The connection starts as `pending` until
the startup accepts or declines it.

A Company session is required, and it must belong to the company identified by
`id`.

### Path Parameters

- `id` (UUID, required): the company's ID.

### Request Body

```json
{
  "startup": "01a173cb-9533-7ebd-87a0-590965ef3653"
}
```

### Response Body

```json
{
  "company": "01a173cb-9533-7eb5-9522-9686fef4f2a4",
  "startup": "01a173cb-9533-7ebd-87a0-590965ef3653",
  "status": "pending",
  "created_at": "2026-09-14T20:08:02.000Z",
  "updated_at": "2026-09-14T20:08:02.000Z"
}
```

- `status`: one of `"pending"`, `"accepted"` or `"declined"`.

### Status Codes

- 201: Successful
- 400: Invalid JSON or invalid UUID
- 401: Not authenticated
- 403: Invalid session
- 404: Company or Startup not found
- 409: A connection with the startup was already requested

## GET /api/company/:id/connection

Fetch all connections requested by a company, newest first.

### Path Parameters

- `id` (UUID, required): the company's ID.

### Query Parameters

- `limit` (int, required)
- `offset` (int, required)

### Response Body

```json
[
  {
    "company": "01a173cb-9533-7eb5-9522-9686fef4f2a4",
    "startup": "01a173cb-9533-7ebd-87a0-590965ef3653",
    "status": "accepted",
    "created_at": "2026-09-14T20:08:02.000Z",
    "updated_at": "2026-09-15T20:08:02.000Z"
  }
]
```

### Status Codes

- 200: Successful
- 400: Invalid UUID, or missing, invalid or incomplete query parameters

## GET /api/startup/:id/connection

Fetch all connections received by a startup, newest first.

### Path Parameters

- `id` (UUID, required): the startup's ID.

### Query Parameters

- `limit` (int, required)
- `offset` (int, required)

### Response Body

```json
[
  {
    "company": "01a173cb-9533-7eb5-9522-9686fef4f2a4",
    "startup": "01a173cb-9533-7ebd-87a0-590965ef3653",
    "status": "pending",
    "created_at": "2026-09-14T20:08:02.000Z",
    "updated_at": "2026-09-14T20:08:02.000Z"
  }
]
```

### Status Codes

- 200: Successful
- 400: Invalid UUID, or missing, invalid or incomplete query parameters

## PATCH /api/startup/:id/connection/:company_id

Accept or decline a pending connection request received by a startup.

A Startup session is required, and it must belong to the startup identified by
`id`.

### Path Parameters

- `id` (UUID, required): the startup's ID.
- `company_id` (UUID, required): the ID of the company that requested the
  connection.

### Request Body

```json
{
  "status": "accepted"
}
```

- `status`: either `"accepted"` or `"declined"`.

### Response Body

```json
{
  "company": "01a173cb-9533-7eb5-9522-9686fef4f2a4",
  "startup": "01a173cb-9533-7ebd-87a0-590965ef3653",
  "status": "accepted",
  "created_at": "2026-09-14T20:08:02.000Z",
  "updated_at": "2026-09-15T20:08:02.000Z"
}
```

### Status Codes

- 200: Successful
- 400: Invalid JSON, invalid UUID, or invalid status
- 401: Not authenticated
- 403: Invalid session
- 404: No pending connection from the company exists

## DELETE /api/company/:id/connection/:startup_id

Delete the connection between a company and a startup. The company identified
by the path must match the current Company session.

### Path Parameters

- `id` (UUID, required): the company's ID.
- `startup_id` (UUID, required): the startup's ID.

### Response Body

The deleted connection:

```json
{
  "company": "01a173cb-9533-7eb5-9522-9686fef4f2a4",
  "startup": "01a173cb-9533-7ebd-87a0-590965ef3653",
  "status": "declined",
  "created_at": "2026-09-14T20:08:02.000Z",
  "updated_at": "2026-09-15T20:08:02.000Z"
}
```

### Status Codes

- 200: Successful
- 400: Invalid UUID format
- 401: Not authenticated
- 403: Invalid session
- 404: Connection not found

## DELETE /api/startup/:id/connection/:company_id

Delete the connection between a startup and a company. The startup identified
by the path must match the current Startup session.

### Path Parameters

- `id` (UUID, required): the startup's ID.
- `company_id` (UUID, required): the company's ID.

### Response Body

The deleted connection:

```json
{
  "company": "01a173cb-9533-7eb5-9522-9686fef4f2a4",
  "startup": "01a173cb-9533-7ebd-87a0-590965ef3653",
  "status": "accepted",
  "created_at": "2026-09-14T20:08:02.000Z",
  "updated_at": "2026-09-15T20:08:02.000Z"
}
```

### Status Codes

- 200: Successful
- 400: Invalid UUID format
- 401: Not authenticated
- 403: Invalid session
- 404: Connection not found
