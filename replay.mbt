///|
pub(all) struct ReplayStep {
  kind : String
  transition : String?
  label : String?
  event_index : Int32?
  cost : Int32
  before : Array[Int32]
  after : Array[Int32]
}

///|
pub(all) struct Replay {
  cost : Int64
  consumed : Int32
  marking : Array[Int32]
  steps : Array[ReplayStep]
}

///|
pub fn replay(
  net : Net,
  trace : Array[String],
  moves : Array[Move],
  costs~ : Costs = default_costs(),
  limits~ : Limits = default_limits(),
) -> Replay raise AlignmentError {
  validate_options(trace, costs, limits)
  for count in net.initial {
    if count > limits.tokens {
      raise Limit("initial marking tokens")
    }
  }
  if moves.length() > limits.edges {
    raise Limit("replay steps")
  }
  let mut marking = net.initial.copy()
  let mut position = 0
  let mut total = 0L
  let steps : Array[ReplayStep] = []
  for movement in moves {
    let before = marking.copy()
    let (kind, transition, label, event_index, cost) = match movement {
      LogOnly => {
        if position >= trace.length() {
          raise Invalid("log move beyond end of trace")
        }
        let index = position
        position += 1
        ("log", None, Some(trace[index]), Some(index), costs.log_move)
      }
      Synchronous(index) | ModelOnly(index) => {
        if index < 0 || index >= net.transitions.length() {
          raise Invalid("unknown transition in alignment")
        }
        if !net.enabled(marking, index) {
          raise Invalid("alignment fires a disabled transition")
        }
        let t = net.transitions[index]
        let tuple = match movement {
          Synchronous(_) => {
            if position >= trace.length() || t.label != Some(trace[position]) {
              raise Invalid("synchronous move does not match trace label")
            }
            let event_index = position
            position += 1
            ("sync", Some(t.id), t.label, Some(event_index), costs.synchronous)
          }
          _ =>
            (
              "model",
              Some(t.id),
              t.label,
              None,
              if t.label is None {
                costs.silent
              } else {
                costs.model_move
              },
            )
        }
        marking = net.fire(marking, index, limits.tokens)
        tuple
      }
    }
    total += cost.to_int64()
    steps.push({
      kind,
      transition,
      label,
      event_index,
      cost,
      before,
      after: marking.copy(),
    })
  }
  if position != trace.length() || marking != net.target {
    raise Invalid("alignment does not consume trace at the exact final marking")
  }
  { cost: total, consumed: position, marking, steps, }
}
