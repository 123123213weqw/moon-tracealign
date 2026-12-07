///|
pub(all) enum Move {
  Synchronous(Int32)
  LogOnly
  ModelOnly(Int32)
}

///|
pub(all) struct Alignment {
  cost : Int64
  moves : Array[Move]
  visited_states : Int32
  discovered_states : Int32
  explored_edges : Int32
}

///|
priv struct SearchNode {
  marking : Array[Int32]
  position : Int32
  mut distance : Int64
  mut previous : Int32
  mut movement : Move
  mut settled : Bool
}

///|
fn key(marking : Array[Int32], position : Int32) -> String {
  let result = StringBuilder()
  result.write_string(position.to_string())
  for token in marking {
    result.write_string(",")
    result.write_string(token.to_string())
  }
  result.to_string()
}

///|
priv struct Search {
  nodes : Array[SearchNode]
  seen : Map[String, Int32]
  queue : Array[QueueItem]
  limits : Limits
  mut edges : Int32
}

///|
fn Search::offer(
  self : Search,
  marking : Array[Int32],
  position : Int32,
  distance : Int64,
  previous : Int32,
  movement : Move,
) -> Unit raise AlignmentError {
  if self.edges >= self.limits.edges {
    raise Limit("explored edges")
  }
  self.edges += 1
  let fingerprint = key(marking, position)
  let index = match self.seen.get(fingerprint) {
    Some(index) => {
      let old = self.nodes[index]
      if distance >= old.distance {
        return
      }
      old.distance = distance
      old.previous = previous
      old.movement = movement
      index
    }
    None => {
      if self.nodes.length() >= self.limits.states {
        raise Limit("discovered states")
      }
      let index = self.nodes.length()
      self.nodes.push({
        marking,
        position,
        distance,
        previous,
        movement,
        settled: false,
      })
      self.seen[fingerprint] = index
      index
    }
  }
  queue_push(self.queue, { distance, node: index, })
}

///|
pub fn align(
  net : Net,
  trace : Array[String],
  costs~ : Costs = default_costs(),
  limits~ : Limits = default_limits(),
) -> Alignment raise AlignmentError {
  validate_options(trace, costs, limits)
  for m in [net.initial, net.target] {
    for count in m {
      if count > limits.tokens {
        raise Limit("initial or final marking tokens")
      }
    }
  }
  let nodes : Array[SearchNode] = [
    {
      marking: net.initial.copy(),
      position: 0,
      distance: 0L,
      previous: -1,
      movement: LogOnly,
      settled: false,
    },
  ]
  let search : Search = {
    nodes,
    seen: Map([(key(net.initial, 0), 0)]),
    queue: [{ distance: 0L, node: 0, }],
    limits,
    edges: 0,
  }
  let mut visited = 0
  while queue_pop(search.queue) is Some(item) {
    let node = nodes[item.node]
    if node.settled || item.distance != node.distance {
      continue
    }
    node.settled = true
    visited += 1
    if node.position == trace.length() && node.marking == net.target {
      let backwards : Array[Move] = []
      let mut current = item.node
      while nodes[current].previous != -1 {
        backwards.push(nodes[current].movement)
        current = nodes[current].previous
      }
      let moves = Array::makei(backwards.length(), fn(i) {
        backwards[backwards.length() - i - 1]
      })
      return {
        cost: node.distance,
        moves,
        visited_states: visited,
        discovered_states: nodes.length(),
        explored_edges: search.edges,
      }
    }
    for i in 0..<net.transitions.length() {
      if !net.enabled(node.marking, i) {
        continue
      }
      let next = net.fire(node.marking, i, limits.tokens)
      let transition = net.transitions[i]
      if transition.label is Some(label) &&
        node.position < trace.length() &&
        trace[node.position] == label {
        search.offer(
          next,
          node.position + 1,
          node.distance + costs.synchronous.to_int64(),
          item.node,
          Synchronous(i),
        )
      }
      let cost = if transition.label is None {
        costs.silent
      } else {
        costs.model_move
      }
      search.offer(
        next,
        node.position,
        node.distance + cost.to_int64(),
        item.node,
        ModelOnly(i),
      )
    }
    if node.position < trace.length() {
      search.offer(
        node.marking,
        node.position + 1,
        node.distance + costs.log_move.to_int64(),
        item.node,
        LogOnly,
      )
    }
  }
  raise NoAlignment
}
