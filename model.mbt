///|
pub(all) suberror AlignmentError {
  Invalid(String)
  Limit(String)
  NoAlignment
}

///|
pub(all) struct Transition {
  id : String
  label : String?
  consume : Array[Int32]
  produce : Array[Int32]
}

///|
pub struct Net {
  priv places : Array[String]
  priv transitions : Array[Transition]
  priv initial : Array[Int32]
  priv target : Array[Int32]
}

///|
fn valid_name(value : String) -> Bool {
  !value.is_empty() &&
  value.length() <= 256 &&
  value.iter().all(fn(c) { c.to_int() >= 32 && c.to_int() != 127 })
}

///|
pub fn Net::new(
  places : Array[String],
  transitions : Array[Transition],
  initial : Array[Int32],
  target : Array[Int32],
) -> Net raise AlignmentError {
  if places.is_empty() ||
    places.length() > 64 ||
    transitions.length() > 256 ||
    initial.length() != places.length() ||
    target.length() != places.length() {
    raise Invalid(
      "net dimensions exceed limits or markings do not match places",
    )
  }
  let place_ids : Map[String, Bool] = Map([])
  for name in places {
    if !valid_name(name) || place_ids.contains(name) {
      raise Invalid("place names must be nonempty and unique")
    }
    place_ids[name] = true
  }
  let transition_ids : Map[String, Bool] = Map([])
  let owned : Array[Transition] = []
  for t in transitions {
    if !valid_name(t.id) ||
      transition_ids.contains(t.id) ||
      t.consume.length() != places.length() ||
      t.produce.length() != places.length() {
      raise Invalid("invalid transition id or arc vector dimensions")
    }
    if t.label is Some(label) && !valid_name(label) {
      raise Invalid("visible labels must be nonempty")
    }
    transition_ids[t.id] = true
    for weight in t.consume {
      if weight < 0 || weight > 1000000 {
        raise Invalid("invalid input arc weight")
      }
    }
    for weight in t.produce {
      if weight < 0 || weight > 1000000 {
        raise Invalid("invalid output arc weight")
      }
    }
    owned.push({
      id: t.id,
      label: t.label,
      consume: t.consume.copy(),
      produce: t.produce.copy(),
    })
  }
  for value in initial {
    if value < 0 || value > 1000000 {
      raise Invalid("invalid initial token count")
    }
  }
  for value in target {
    if value < 0 || value > 1000000 {
      raise Invalid("invalid final token count")
    }
  }
  {
    places: places.copy(),
    transitions: owned,
    initial: initial.copy(),
    target: target.copy(),
  }
}

///|
pub fn Net::initial_marking(self : Net) -> Array[Int32] {
  self.initial.copy()
}

///|
pub fn Net::final_marking(self : Net) -> Array[Int32] {
  self.target.copy()
}

///|
pub fn Net::place_names(self : Net) -> Array[String] {
  self.places.copy()
}

///|
fn Net::enabled(self : Net, marking : Array[Int32], index : Int32) -> Bool {
  for i in 0..<marking.length() {
    if marking[i] < self.transitions[index].consume[i] {
      return false
    }
  }
  true
}

///|
fn Net::fire(
  self : Net,
  marking : Array[Int32],
  index : Int32,
  max_tokens : Int32,
) -> Array[Int32] raise AlignmentError {
  let t = self.transitions[index]
  let result : Array[Int32] = []
  for i in 0..<marking.length() {
    let value = marking[i] - t.consume[i] + t.produce[i]
    if value > max_tokens {
      raise Limit("tokens per place")
    }
    result.push(value)
  }
  result
}
