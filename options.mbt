///|
pub(all) struct Costs {
  synchronous : Int32
  log_move : Int32
  model_move : Int32
  silent : Int32
}

///|
pub(all) struct Limits {
  states : Int32
  edges : Int32
  tokens : Int32
}

///|
pub fn default_costs() -> Costs {
  { synchronous: 0, log_move: 1, model_move: 1, silent: 0, }
}

///|
pub fn default_limits() -> Limits {
  { states: 100000, edges: 2000000, tokens: 1000, }
}

///|
fn validate_options(
  trace : Array[String],
  costs : Costs,
  limits : Limits,
) -> Unit raise AlignmentError {
  if trace.length() > 10000 {
    raise Limit("trace length")
  }
  for label in trace {
    if !valid_name(label) {
      raise Invalid("invalid trace label")
    }
  }
  for c in [costs.synchronous, costs.log_move, costs.model_move, costs.silent] {
    if c < 0 || c > 1000000 {
      raise Invalid("move costs must be in [0,1000000]")
    }
  }
  if limits.states < 1 ||
    limits.states > 1000000 ||
    limits.edges < 1 ||
    limits.edges > 10000000 ||
    limits.tokens < 1 ||
    limits.tokens > 1000000 {
    raise Invalid("invalid search limits")
  }
}
