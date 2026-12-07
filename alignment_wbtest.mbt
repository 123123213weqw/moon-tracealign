///|
fn chain() -> Net raise AlignmentError {
  Net::new(
    ["start", "middle", "end"],
    [
      {
        id: "open",
        label: Some("open"),
        consume: [1, 0, 0],
        produce: [0, 1, 0],
      },
      {
        id: "close",
        label: Some("close"),
        consume: [0, 1, 0],
        produce: [0, 0, 1],
      },
    ],
    [1, 0, 0],
    [0, 0, 1],
  )
}

///|
test "exact match, missing event and unexpected event have replayable costs" {
  let net = chain()
  for
    (trace, cost) in [
      (["open", "close"], 0L),
      (["close"], 1L),
      (["open", "noise", "close"], 1L),
      (["close", "open"], 2L),
    ] {
    let result = align(net, trace)
    assert_eq(result.cost, cost)
    let evidence = replay(net, trace, result.moves)
    assert_eq(evidence.cost, result.cost)
    assert_eq(evidence.marking, net.final_marking())
  }
}

///|
test "empty trace retains necessary visible model moves" {
  let result = align(chain(), [])
  assert_eq(result.cost, 2L)
  assert_eq(replay(chain(), [], result.moves).consumed, 0)
}

///|
test "silent loops terminate and duplicate visible labels are disambiguated by marking" {
  let net = Net::new(
    ["s", "a", "b", "e"],
    [
      {
        id: "cycle",
        label: None,
        consume: [1, 0, 0, 0],
        produce: [1, 0, 0, 0],
      },
      {
        id: "wrong",
        label: Some("go"),
        consume: [1, 0, 0, 0],
        produce: [0, 1, 0, 0],
      },
      {
        id: "right",
        label: Some("go"),
        consume: [1, 0, 0, 0],
        produce: [0, 0, 1, 0],
      },
      {
        id: "finish",
        label: Some("done"),
        consume: [0, 0, 1, 0],
        produce: [0, 0, 0, 1],
      },
    ],
    [1, 0, 0, 0],
    [0, 0, 0, 1],
  )
  let result = align(net, ["go", "done"])
  assert_eq(result.cost, 0L)
  let evidence = replay(net, ["go", "done"], result.moves)
  assert_eq(evidence.steps[0].transition, Some("right"))
}

///|
test "parallel branches accept both observed orders" {
  let net = Net::new(
    ["start", "a", "b", "done_a", "done_b", "end"],
    [
      {
        id: "split",
        label: None,
        consume: [1, 0, 0, 0, 0, 0],
        produce: [0, 1, 1, 0, 0, 0],
      },
      {
        id: "a",
        label: Some("a"),
        consume: [0, 1, 0, 0, 0, 0],
        produce: [0, 0, 0, 1, 0, 0],
      },
      {
        id: "b",
        label: Some("b"),
        consume: [0, 0, 1, 0, 0, 0],
        produce: [0, 0, 0, 0, 1, 0],
      },
      {
        id: "join",
        label: None,
        consume: [0, 0, 0, 1, 1, 0],
        produce: [0, 0, 0, 0, 0, 1],
      },
    ],
    [1, 0, 0, 0, 0, 0],
    [0, 0, 0, 0, 0, 1],
  )
  for trace in [["a", "b"], ["b", "a"]] {
    let result = align(net, trace)
    assert_eq(result.cost, 0L)
    assert_eq(replay(net, trace, result.moves).marking, [0, 0, 0, 0, 0, 1])
  }
}

///|
test "weighted arcs use complete token requirements and own input arrays" {
  let tokens = [2, 0]
  let consume = [2, 0]
  let net = Net::new(
    ["s", "e"],
    [{ id: "ship", label: Some("ship"), consume, produce: [0, 2], }],
    tokens,
    [0, 2],
  )
  tokens[0] = 0
  consume[0] = 100
  let result = align(net, ["ship"])
  assert_eq(result.cost, 0L)
  assert_eq(replay(net, ["ship"], result.moves).marking, [0, 2])
}
