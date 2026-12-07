"""Check JSON CLI results with a full-graph Bellman-Ford oracle and witness replay."""

from collections import deque
import copy
import hashlib
import json
import os
from pathlib import Path
import random
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
MOON = os.environ.get("MOON_BIN", "moon")
BUILD = ROOT / "_build"
BUILD.mkdir(exist_ok=True)
DEFAULT = {"synchronous": 0, "log_move": 1, "model_move": 1, "silent": 0}


def markings(net):
    """Enumerate the ordinary P/T net before constructing the trace product."""
    start = tuple(net["initial"])
    states = [start]
    index = {start: 0}
    edges = []
    todo = deque([start])
    while todo:
        marking = todo.popleft()
        source = index[marking]
        for ordinal, transition in enumerate(net["transitions"]):
            if any(have < need for have, need in zip(marking, transition["consume"], strict=True)):
                continue
            target = tuple(
                have - need + out for have, need, out in
                zip(marking, transition["consume"], transition["produce"], strict=True)
            )
            if target not in index:
                assert len(states) < 512, "verification fixture exceeds its declared finite graph budget"
                index[target] = len(states)
                states.append(target)
                todo.append(target)
            edges.append((source, index[target], ordinal))
    return states, edges


def reference(request):
    net, trace = request["net"], request["trace"]
    costs = request.get("costs", DEFAULT)
    states, model_edges = markings(net)
    if tuple(net["final"]) not in states:
        return None
    width = len(trace) + 1
    distances = [float("inf")] * (len(states) * width)
    distances[0] = 0
    edges = []
    for position in range(width):
        for source in range(len(states)):
            if position < len(trace):
                edges.append((source * width + position, source * width + position + 1, costs["log_move"]))
        for source, target, ordinal in model_edges:
            label = net["transitions"][ordinal]["label"]
            cost = costs["silent" if label is None else "model_move"]
            edges.append((source * width + position, target * width + position, cost))
            if position < len(trace) and label is not None and trace[position] == label:
                edges.append((source * width + position, target * width + position + 1, costs["synchronous"]))
    # Dense relaxation over a materialized graph differs from the MoonBit heap search.
    for _pass in range(len(distances) - 1):
        changed = False
        for source, target, cost in edges:
            if distances[source] + cost < distances[target]:
                distances[target] = distances[source] + cost
                changed = True
        if not changed:
            break
    result = distances[states.index(tuple(net["final"])) * width + len(trace)]
    return None if result == float("inf") else result


def validate_witness(request, result):
    net, trace = request["net"], request["trace"]
    costs = request.get("costs", DEFAULT)
    transitions = {t["id"]: t for t in net["transitions"]}
    marking = net["initial"].copy()
    position = total = 0
    for step in result["steps"]:
        assert step["before"] == marking
        if step["kind"] == "log":
            assert step["transition"] is None and step["event_index"] == position
            assert step["label"] == trace[position]
            cost = costs["log_move"]
            position += 1
        else:
            transition = transitions[step["transition"]]
            assert step["label"] == transition["label"]
            assert all(have >= need for have, need in zip(marking, transition["consume"], strict=True))
            marking = [
                have - need + out for have, need, out in
                zip(marking, transition["consume"], transition["produce"], strict=True)
            ]
            if step["kind"] == "sync":
                assert step["event_index"] == position and transition["label"] == trace[position]
                cost = costs["synchronous"]
                position += 1
            else:
                assert step["kind"] == "model" and step["event_index"] is None
                cost = costs["silent" if transition["label"] is None else "model_move"]
        assert step["after"] == marking and step["cost"] == cost
        total += cost
    assert position == len(trace) == result["consumed"]
    assert marking == net["final"] == result["final_marking"]
    assert total == result["cost"] and result["optimal"]


def invoke(executable, request, file):
    file.write_text(json.dumps(request), encoding="utf-8")
    result = subprocess.run(
        ["node", str(executable), str(file)], capture_output=True, text=True, encoding="utf-8", timeout=20,
    )
    parsed = json.loads(result.stdout)
    assert (result.returncode == 0) == parsed["ok"], (result.returncode, parsed, result.stderr)
    return parsed


def main():
    subprocess.run([MOON, "build", "--target", "js", "--deny-warn"], cwd=ROOT, check=True)
    executable = BUILD / "js/debug/build/cmd/main/main.js"
    rng = random.Random(20261208)
    records = []
    source = json.loads((ROOT / "examples/pm4py/SOURCE.json").read_text(encoding="utf-8"))
    for name, expected in source["sha256"].items():
        assert hashlib.sha256((ROOT / "examples/pm4py" / name).read_bytes()).hexdigest() == expected
    with tempfile.TemporaryDirectory(dir=BUILD) as scratch:
        file = Path(scratch) / "request.json"

        def check(request, name):
            expected = reference(request)
            actual = invoke(executable, request, file)
            if expected is None:
                assert actual.get("error") == "unreachable", (name, actual)
            else:
                assert actual["ok"] and actual["cost"] == expected, (name, expected, actual)
                validate_witness(request, actual)
            return actual

        for path in sorted((ROOT / "examples").glob("*.json")):
            request = json.loads(path.read_text(encoding="utf-8"))
            actual = check(request, path.name)
            records.append({"case": path.name, "cost": actual.get("cost"), "states": actual.get("discovered_states")})
        for path in sorted((ROOT / "examples/pm4py").glob("case-*.json")):
            request = json.loads(path.read_text(encoding="utf-8"))
            actual = check(request, path.name)
            records.append({"case": "pm4py/" + path.name, "cost": actual["cost"], "states": actual["discovered_states"]})
            for kind in ("missing", "unexpected"):
                altered = copy.deepcopy(request)
                if kind == "missing":
                    del altered["trace"][0]
                else:
                    altered["trace"].insert(2, "unregistered extra activity")
                check(altered, path.name + "-" + kind)
        for index in range(120):
            count = rng.randint(2, 6)
            transitions = []
            for ordinal in range(rng.randint(1, 12)):
                start, end = rng.randrange(count), rng.randrange(count)
                tokens = 2 if index % 3 == 0 else 1
                transitions.append({
                    "id": f"t{ordinal}", "label": rng.choice(["a", "b", "c", None]),
                    "consume": [tokens if i == start else 0 for i in range(count)],
                    "produce": [tokens if i == end else 0 for i in range(count)],
                })
            initial, target = rng.randrange(count), rng.randrange(count)
            request = {
                "net": {
                    "places": [f"p{i}" for i in range(count)], "transitions": transitions,
                    "initial": [tokens if i == initial else 0 for i in range(count)],
                    "final": [tokens if i == target else 0 for i in range(count)],
                },
                "trace": [rng.choice(["a", "b", "c", "noise"]) for _ in range(rng.randint(0, 8))],
                "costs": {key: rng.randrange(6) for key in DEFAULT},
            }
            check(request, f"random-{index}")
        malformed = json.loads((ROOT / "examples/release.json").read_text(encoding="utf-8"))
        for limit in [{"states": 1, "edges": 1000, "tokens": 100}, {"states": 1000, "edges": 1, "tokens": 100}]:
            actual = invoke(executable, {**malformed, "limits": limit}, file)
            assert actual.get("error") == "limit"
        for invalid in [
            {**malformed, "unknown": 1},
            {**malformed, "costs": {**DEFAULT, "silent": -1}},
            {**malformed, "net": {**malformed["net"], "inhibitor": []}},
        ]:
            actual = invoke(executable, invalid, file)
            assert actual.get("error") == "invalid"
    report = {
        "status": "passed", "oracle": "full reachable graph + Bellman-Ford + independent witness replay",
        "seed": 20261208, "random_models": 120, "public_traces": 6, "public_trace_mutations": 12,
        "failure_cases": 5, "cases": records, "pm4py_source_commit": source["commit"],
    }
    text = json.dumps(report, indent=2)
    (BUILD / "verification.json").write_text(text + "\n", encoding="utf-8")
    print(text)


if __name__ == "__main__":
    main()
