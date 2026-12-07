///|
fn object(
  value : Json,
  allowed : Array[String],
) -> Map[String, Json] raise AlignmentError {
  guard value is Object(fields) else { raise Invalid("expected JSON object") }
  for name, _ in fields {
    if !allowed.contains(name) {
      raise Invalid("unknown field " + name)
    }
  }
  fields
}

///|
fn required(
  fields : Map[String, Json],
  name : String,
) -> Json raise AlignmentError {
  guard fields.get(name) is Some(value) else {
    raise Invalid("missing field " + name)
  }
  value
}

///|
fn array(value : Json) -> Array[Json] raise AlignmentError {
  guard value is Array(values) else { raise Invalid("expected JSON array") }
  values
}

///|
fn string(value : Json) -> String raise AlignmentError {
  guard value is String(value) else { raise Invalid("expected JSON string") }
  value
}

///|
fn integer(value : Json) -> Int32 raise AlignmentError {
  guard value is Number(number, ..) else {
    raise Invalid("expected JSON integer")
  }
  if !(number >= 0.0 && number <= 10000000.0) ||
    number != number.to_int().to_double() {
    raise Invalid("expected exact integer in [0,10000000]")
  }
  number.to_int()
}

///|
fn integers(value : Json) -> Array[Int32] raise AlignmentError {
  let values = array(value)
  if values.length() > 64 {
    raise Invalid("marking or arc vector exceeds 64 places")
  }
  let result = []
  for value in values {
    result.push(integer(value))
  }
  result
}

///|
fn strings(value : Json) -> Array[String] raise AlignmentError {
  let values = array(value)
  if values.length() > 10000 {
    raise Limit("string sequence length")
  }
  let result = []
  for value in values {
    result.push(string(value))
  }
  result
}

///|
pub fn net_from_json(value : Json) -> Net raise AlignmentError {
  let fields = object(value, ["places", "transitions", "initial", "final"])
  let places = strings(required(fields, "places"))
  if places.is_empty() || places.length() > 64 {
    raise Invalid("expected 1 to 64 places")
  }
  let input = array(required(fields, "transitions"))
  if input.length() > 256 {
    raise Invalid("expected at most 256 transitions")
  }
  let transitions : Array[Transition] = []
  for value in input {
    let t = object(value, ["id", "label", "consume", "produce"])
    let label = match required(t, "label") {
      Null => None
      value => Some(string(value))
    }
    transitions.push({
      id: string(required(t, "id")),
      label,
      consume: integers(required(t, "consume")),
      produce: integers(required(t, "produce")),
    })
  }
  Net::new(
    places,
    transitions,
    integers(required(fields, "initial")),
    integers(required(fields, "final")),
  )
}

///|
fn costs_from_json(value : Json) -> Costs raise AlignmentError {
  let fields = object(value, ["synchronous", "log_move", "model_move", "silent"])
  {
    synchronous: integer(required(fields, "synchronous")),
    log_move: integer(required(fields, "log_move")),
    model_move: integer(required(fields, "model_move")),
    silent: integer(required(fields, "silent")),
  }
}

///|
fn limits_from_json(value : Json) -> Limits raise AlignmentError {
  let fields = object(value, ["states", "edges", "tokens"])
  {
    states: integer(required(fields, "states")),
    edges: integer(required(fields, "edges")),
    tokens: integer(required(fields, "tokens")),
  }
}

///|
fn optional_string(value : String?) -> Json {
  match value {
    Some(value) => Json(value)
    None => Json::null()
  }
}

///|
pub fn run_request(value : Json) -> Json raise AlignmentError {
  let fields = object(value, ["net", "trace", "costs", "limits"])
  let net = net_from_json(required(fields, "net"))
  let trace = strings(required(fields, "trace"))
  let costs = match fields.get("costs") {
    Some(value) => costs_from_json(value)
    None => default_costs()
  }
  let limits = match fields.get("limits") {
    Some(value) => limits_from_json(value)
    None => default_limits()
  }
  let result = align(net, trace, costs~, limits~)
  let witness = replay(net, trace, result.moves, costs~, limits~)
  if result.cost != witness.cost {
    raise Invalid("internal witness cost mismatch")
  }
  Json::object({
    "ok": Json(true),
    "optimal": Json(true),
    "cost": Json(result.cost.to_double()),
    "consumed": Json(witness.consumed),
    "final_marking": Json(witness.marking),
    "visited_states": Json(result.visited_states),
    "discovered_states": Json(result.discovered_states),
    "explored_edges": Json(result.explored_edges),
    "steps": Json(
      witness.steps.map(fn(step) {
        Json::object({
          "kind": Json(step.kind),
          "transition": optional_string(step.transition),
          "label": optional_string(step.label),
          "event_index": match step.event_index {
            Some(index) => Json(index)
            None => Json::null()
          },
          "cost": Json(step.cost),
          "before": Json(step.before),
          "after": Json(step.after),
        })
      }),
    ),
  })
}

///|
pub fn AlignmentError::code(self : AlignmentError) -> String {
  match self {
    Invalid(_) => "invalid"
    Limit(_) => "limit"
    NoAlignment => "unreachable"
  }
}

///|
pub fn AlignmentError::message(self : AlignmentError) -> String {
  match self {
    Invalid(message) | Limit(message) => message
    NoAlignment =>
      "exact final marking is unreachable after consuming the trace"
  }
}
