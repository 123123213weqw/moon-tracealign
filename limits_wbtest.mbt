///|
fn expect_error(
  action : () -> Unit raise AlignmentError,
  expected : String,
) -> Unit raise {
  let observed = try {
    action()
    None
  } catch {
    e => Some(e.code())
  }
  assert_eq(observed, Some(expected))
}

///|
test "unreachable is distinct from resource exhaustion" {
  let stuck = Net::new(["s", "end"], [], [1, 0], [0, 1])
  expect_error(() => ignore(align(stuck, [])), "unreachable")
  let grow = Net::new(
    ["p"],
    [{ id: "grow", label: None, consume: [1], produce: [2], }],
    [1],
    [0],
  )
  expect_error(
    () => {
      ignore(align(grow, [], limits={ states: 100, edges: 100, tokens: 2, }))
    },
    "limit",
  )
  expect_error(
    () => {
      ignore(
        align(chain(), ["open", "close"], limits={
          states: 1,
          edges: 100,
          tokens: 2,
        }),
      )
    },
    "limit",
  )
  expect_error(
    () => {
      ignore(
        align(chain(), ["open", "close"], limits={
          states: 100,
          edges: 1,
          tokens: 2,
        }),
      )
    },
    "limit",
  )
}

///|
test "exact final marking rejects leftover concurrent tokens" {
  let net = Net::new(["p", "end"], [], [1, 1], [0, 1])
  expect_error(() => ignore(align(net, [])), "unreachable")
}

///|
test "costs alter the global optimum including paid synchronous moves" {
  let net = Net::new(
    ["s", "e"],
    [{ id: "go", label: Some("go"), consume: [1, 0], produce: [0, 1], }],
    [1, 0],
    [0, 1],
  )
  let costs : Costs = { synchronous: 5, log_move: 1, model_move: 1, silent: 0, }
  let result = align(net, ["go"], costs~)
  assert_eq(result.cost, 2L)
  assert_eq(replay(net, ["go"], result.moves, costs~).cost, 2L)
  expect_error(
    () => {
      ignore(
        align(net, [], costs={
          synchronous: 0,
          log_move: -1,
          model_move: 1,
          silent: 0,
        }),
      )
    },
    "invalid",
  )
}

///|
test "witness replay checks enabledness, trace labels and exact completion" {
  let net = chain()
  expect_error(
    () => ignore(replay(net, ["open", "close"], [Synchronous(1)])),
    "invalid",
  )
  expect_error(
    () => ignore(replay(net, ["close"], [Synchronous(0)])),
    "invalid",
  )
  expect_error(
    () => ignore(replay(net, ["open", "close"], [Synchronous(0)])),
    "invalid",
  )
  expect_error(() => ignore(replay(net, [], [ModelOnly(-1)])), "invalid")
}

///|
test "validation rejects arc mismatches, duplicate ids, invalid tokens and labels" {
  expect_error(
    () => ignore(Net::new(["a", "a"], [], [1, 0], [0, 1])),
    "invalid",
  )
  expect_error(() => ignore(Net::new(["a"], [], [-1], [0])), "invalid")
  expect_error(
    () => {
      ignore(
        Net::new(
          ["a"],
          [{ id: "bad", label: Some(""), consume: [0], produce: [1], }],
          [0],
          [1],
        ),
      )
    },
    "invalid",
  )
  expect_error(
    () => {
      ignore(
        Net::new(
          ["a"],
          [{ id: "bad", label: None, consume: [1, 2], produce: [0], }],
          [0],
          [1],
        ),
      )
    },
    "invalid",
  )
}
