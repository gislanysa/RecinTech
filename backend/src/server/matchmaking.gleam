//// Matchmaking engine: computes compatibility scores and ranked recommendations
//// between Companies' Demands and Startups using persisted PostgreSQL tags,
//// location, stage, and featured status.

import gleam/dynamic/decode
import gleam/int
import gleam/json
import gleam/list
import gleam/option
import gleam/result
import pog
import server/internal
import youid/uuid

pub type MatchError {
  DatabaseError(pog.QueryError)
}

fn pg_uuid_decoder() -> decode.Decoder(uuid.Uuid) {
  use bit_array <- decode.then(decode.bit_array)
  case uuid.from_bit_array(bit_array) {
    Ok(id) -> decode.success(id)
    Error(_) -> decode.failure(uuid.v7(), "Uuid")
  }
}

fn build_reasons(
  seg_hits: Int,
  serv_hits: Int,
  tech_hits: Int,
  exp_hits: Int,
  same_state: Bool,
  is_featured: Bool,
) -> List(String) {
  let r0 = case is_featured {
    True -> ["Startup em destaque"]
    False -> []
  }
  let r1 = case seg_hits > 0 {
    True -> [int.to_string(seg_hits) <> " segmento(s) em comum", ..r0]
    False -> r0
  }
  let r2 = case serv_hits > 0 {
    True -> [int.to_string(serv_hits) <> " serviço(s) compatível(is)", ..r1]
    False -> r1
  }
  let r3 = case tech_hits > 0 {
    True -> [int.to_string(tech_hits) <> " tecnologia(s) em comum", ..r2]
    False -> r2
  }
  let r4 = case exp_hits > 0 {
    True -> [int.to_string(exp_hits) <> " área(s) de expertise", ..r3]
    False -> r3
  }
  let r5 = case same_state {
    True -> ["Mesmo estado da empresa", ..r4]
    False -> r4
  }
  list.reverse(r5)
}

fn compute_score(
  seg_hits: Int,
  seg_total: Int,
  serv_hits: Int,
  serv_total: Int,
  tech_hits: Int,
  tech_total: Int,
  exp_hits: Int,
  exp_total: Int,
  same_state: Bool,
) -> Int {
  let has_any_match = seg_hits + serv_hits + tech_hits + exp_hits > 0
  case has_any_match {
    False -> 0
    True -> {
      let s_seg = case seg_total > 0 {
        True -> { seg_hits * 25 } / seg_total
        False -> 0
      }
      let s_serv = case serv_total > 0 {
        True -> { serv_hits * 25 } / serv_total
        False -> 0
      }
      let s_tech = case tech_total > 0 {
        True -> { tech_hits * 25 } / tech_total
        False -> 0
      }
      let s_exp = case exp_total > 0 {
        True -> { exp_hits * 15 } / exp_total
        False -> 0
      }
      let s_loc = case same_state {
        True -> 10
        False -> 0
      }
      let raw = 50 + { { s_seg + s_serv + s_tech + s_exp + s_loc } / 2 }
      int.min(99, int.max(60, raw))
    }
  }
}

/// Rank active startups for a specific Demand by compatibility score.
pub fn recommend_startups_for_demand(
  database: pog.Connection,
  demand_id: uuid.Uuid,
) -> Result(json.Json, MatchError) {
  let decoder = {
    use id <- decode.field(0, pg_uuid_decoder())
    use name <- decode.field(1, decode.string)
    use stage <- decode.field(2, decode.string)
    use description <- decode.field(3, decode.string)
    use city <- decode.field(4, decode.string)
    use state <- decode.field(5, decode.string)
    use website <- decode.field(6, decode.string)
    use is_featured <- decode.field(7, decode.bool)
    use seg_hits <- decode.field(8, decode.int)
    use seg_total <- decode.field(9, decode.int)
    use serv_hits <- decode.field(10, decode.int)
    use serv_total <- decode.field(11, decode.int)
    use tech_hits <- decode.field(12, decode.int)
    use tech_total <- decode.field(13, decode.int)
    use exp_hits <- decode.field(14, decode.int)
    use exp_total <- decode.field(15, decode.int)
    use same_state <- decode.field(16, decode.bool)

    let score =
      compute_score(
        seg_hits,
        seg_total,
        serv_hits,
        serv_total,
        tech_hits,
        tech_total,
        exp_hits,
        exp_total,
        same_state,
      )

    let reasons =
      build_reasons(
        seg_hits,
        serv_hits,
        tech_hits,
        exp_hits,
        same_state,
        is_featured,
      )

    decode.success(#(
      score,
      is_featured,
      json.object([
        #(
          "startup",
          json.object([
            #("id", internal.uuid_to_json(id)),
            #("name", json.string(name)),
            #("stage", json.string(stage)),
            #("description", json.string(description)),
            #("city", json.string(city)),
            #("state", json.string(state)),
            #("website", json.string(website)),
            #("is_featured", json.bool(is_featured)),
          ]),
        ),
        #("score", json.int(score)),
        #("is_featured", json.bool(is_featured)),
        #("reasons", json.array(reasons, json.string)),
      ]),
    ))
  }

  let sql_query =
    "WITH target AS (
       SELECT d.id, c.state AS company_state,
         (SELECT COUNT(*)::int FROM public.demand_segment WHERE demand_id = d.id) AS seg_total,
         (SELECT COUNT(*)::int FROM public.demand_service WHERE demand_id = d.id) AS serv_total,
         (SELECT COUNT(*)::int FROM public.demand_technology WHERE demand_id = d.id) AS tech_total,
         (SELECT COUNT(*)::int FROM public.demand_expertise WHERE demand_id = d.id) AS exp_total
       FROM public.demand AS d
       INNER JOIN public.company AS c ON c.id = d.company_id
       WHERE d.id = $1::uuid
     )
     SELECT
       s.id,
       s.name,
       s.stage::text,
       s.description,
       s.city,
       s.state,
       s.website,
       s.is_featured,
       (SELECT COUNT(*)::int FROM public.startup_segment ss
        INNER JOIN public.demand_segment ds ON ds.segment_id = ss.segment_id
        WHERE ss.startup_id = s.id AND ds.demand_id = target.id) AS seg_hits,
       target.seg_total,
       (SELECT COUNT(*)::int FROM public.startup_service ss
        INNER JOIN public.demand_service ds ON ds.service_id = ss.service_id
        WHERE ss.startup_id = s.id AND ds.demand_id = target.id) AS serv_hits,
       target.serv_total,
       (SELECT COUNT(*)::int FROM public.startup_technology st
        INNER JOIN public.demand_technology dt ON dt.technology_id = st.technology_id
        WHERE st.startup_id = s.id AND dt.demand_id = target.id) AS tech_hits,
       target.tech_total,
       (SELECT COUNT(*)::int FROM public.startup_expertise se
        INNER JOIN public.demand_expertise de ON de.expertise_id = se.expertise_id
        WHERE se.startup_id = s.id AND de.demand_id = target.id) AS exp_hits,
       target.exp_total,
       (LOWER(s.state) = LOWER(target.company_state)) AS same_state
     FROM public.startup AS s
     CROSS JOIN target
     WHERE s.is_active = TRUE;"

  use returned <- result.map(
    pog.query(sql_query)
    |> pog.parameter(pog.text(uuid.to_string(demand_id)))
    |> pog.returning(decoder)
    |> pog.execute(database)
    |> result.map_error(DatabaseError),
  )

  returned.rows
  |> list.filter(fn(item) { item.0 > 0 })
  |> list.sort(fn(a, b) {
    case a.1, b.1 {
      True, False -> gleam_order_lt()
      False, True -> gleam_order_gt()
      _, _ -> int.compare(b.0, a.0)
    }
  })
  |> list.map(fn(item) { item.2 })
  |> json.array(fn(x) { x })
}

/// Rank open Demands for a specific Startup by compatibility score.
pub fn recommend_demands_for_startup(
  database: pog.Connection,
  startup_id: uuid.Uuid,
) -> Result(json.Json, MatchError) {
  let decoder = {
    use id <- decode.field(0, pg_uuid_decoder())
    use company_id <- decode.field(1, pg_uuid_decoder())
    use company_name <- decode.field(2, decode.string)
    use title <- decode.field(3, decode.string)
    use description <- decode.field(4, decode.string)
    use budget <- decode.field(5, decode.optional(decode.float))
    use seg_hits <- decode.field(6, decode.int)
    use seg_total <- decode.field(7, decode.int)
    use serv_hits <- decode.field(8, decode.int)
    use serv_total <- decode.field(9, decode.int)
    use tech_hits <- decode.field(10, decode.int)
    use tech_total <- decode.field(11, decode.int)
    use exp_hits <- decode.field(12, decode.int)
    use exp_total <- decode.field(13, decode.int)
    use same_state <- decode.field(14, decode.bool)

    let score =
      compute_score(
        seg_hits,
        seg_total,
        serv_hits,
        serv_total,
        tech_hits,
        tech_total,
        exp_hits,
        exp_total,
        same_state,
      )

    let reasons =
      build_reasons(seg_hits, serv_hits, tech_hits, exp_hits, same_state, False)

    let budget_json = case budget {
      option.Some(b) -> json.float(b)
      option.None -> json.null()
    }

    decode.success(#(
      score,
      json.object([
        #("id", internal.uuid_to_json(id)),
        #("company_id", internal.uuid_to_json(company_id)),
        #("company_name", json.string(company_name)),
        #("title", json.string(title)),
        #("description", json.string(description)),
        #("budget", budget_json),
        #("score", json.int(score)),
        #("reasons", json.array(reasons, json.string)),
      ]),
    ))
  }

  let sql_query =
    "WITH target_startup AS (
       SELECT id, state FROM public.startup WHERE id = $1::uuid
     )
     SELECT
       d.id,
       d.company_id,
       c.name AS company_name,
       d.title,
       d.description,
       d.budget::float8,
       (SELECT COUNT(*)::int FROM public.demand_segment ds
        INNER JOIN public.startup_segment ss ON ss.segment_id = ds.segment_id
        WHERE ds.demand_id = d.id AND ss.startup_id = target_startup.id) AS seg_hits,
       (SELECT COUNT(*)::int FROM public.demand_segment WHERE demand_id = d.id) AS seg_total,
       (SELECT COUNT(*)::int FROM public.demand_service ds
        INNER JOIN public.startup_service ss ON ss.service_id = ds.service_id
        WHERE ds.demand_id = d.id AND ss.startup_id = target_startup.id) AS serv_hits,
       (SELECT COUNT(*)::int FROM public.demand_service WHERE demand_id = d.id) AS serv_total,
       (SELECT COUNT(*)::int FROM public.demand_technology dt
        INNER JOIN public.startup_technology st ON st.technology_id = dt.technology_id
        WHERE dt.demand_id = d.id AND st.startup_id = target_startup.id) AS tech_hits,
       (SELECT COUNT(*)::int FROM public.demand_technology WHERE demand_id = d.id) AS tech_total,
       (SELECT COUNT(*)::int FROM public.demand_expertise de
        INNER JOIN public.startup_expertise se ON se.expertise_id = de.expertise_id
        WHERE de.demand_id = d.id AND se.startup_id = target_startup.id) AS exp_hits,
       (SELECT COUNT(*)::int FROM public.demand_expertise WHERE demand_id = d.id) AS exp_total,
       (LOWER(c.state) = LOWER(target_startup.state)) AS same_state
     FROM public.demand AS d
     INNER JOIN public.company AS c ON c.id = d.company_id
     CROSS JOIN target_startup
     WHERE d.demand_status = 'open_demand' AND c.is_active = TRUE;"

  use returned <- result.map(
    pog.query(sql_query)
    |> pog.parameter(pog.text(uuid.to_string(startup_id)))
    |> pog.returning(decoder)
    |> pog.execute(database)
    |> result.map_error(DatabaseError),
  )

  returned.rows
  |> list.filter(fn(item) { item.0 > 0 })
  |> list.sort(fn(a, b) { int.compare(b.0, a.0) })
  |> list.map(fn(item) { item.1 })
  |> json.array(fn(x) { x })
}

import gleam/order

fn gleam_order_lt() -> order.Order {
  order.Lt
}

fn gleam_order_gt() -> order.Order {
  order.Gt
}
