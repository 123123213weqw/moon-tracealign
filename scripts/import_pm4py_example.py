"""Normalize the two pinned PM4Py demonstration fixtures, preserving net semantics."""

import hashlib
import json
from pathlib import Path
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "examples/pm4py"


def load():
    document = ET.parse(SOURCE / "running-example.pnml")
    net = document.getroot().find("net")
    places = list(net.iter("place"))
    places = [place for place in places if "id" in place.attrib]
    indices = {place.attrib["id"]: i for i, place in enumerate(places)}
    transitions = []
    by_id = {}
    for node in net.iter("transition"):
        invisible = any(tool.get("activity") == "$invisible$" for tool in node.findall("toolspecific"))
        row = {
            "id": node.attrib["id"], "label": None if invisible else node.findtext("name/text"),
            "consume": [0] * len(places), "produce": [0] * len(places),
        }
        transitions.append(row)
        by_id[row["id"]] = row
    for arc in net.iter("arc"):
        source, target = arc.attrib["source"], arc.attrib["target"]
        weight = int(arc.findtext("inscription/text", "1"))
        if source in indices:
            by_id[target]["consume"][indices[source]] += weight
        else:
            by_id[source]["produce"][indices[target]] += weight
    initial = [int(place.findtext("initialMarking/text", "0")) for place in places]
    target = [0] * len(places)
    markings = net.findall("finalmarkings/marking")
    assert len(markings) == 1
    for place in markings[0].findall("place"):
        target[indices[place.attrib["idref"]]] = int(place.findtext("text"))
    normalized = {
        "places": [place.attrib["id"] for place in places],
        "transitions": transitions, "initial": initial, "final": target,
    }
    traces = []
    for trace in ET.parse(SOURCE / "running-example.xes").getroot().findall("trace"):
        events = [
            next(item.attrib["value"] for item in event.findall("string") if item.get("key") == "concept:name")
            for event in trace.findall("event")
        ]
        traces.append(events)
    return normalized, traces


def main():
    net, traces = load()
    for index, trace in enumerate(traces):
        request = {"net": net, "trace": trace}
        (SOURCE / f"case-{index + 1}.json").write_text(
            json.dumps(request, indent=2) + "\n", encoding="utf-8",
        )
    source = json.loads((SOURCE / "SOURCE.json").read_text(encoding="utf-8"))
    source["sha256"] = {
        path.name: hashlib.sha256(path.read_bytes()).hexdigest()
        for path in [SOURCE / "running-example.pnml", SOURCE / "running-example.xes"]
    }
    (SOURCE / "SOURCE.json").write_text(json.dumps(source, indent=2) + "\n", encoding="utf-8")
    print(f"Normalized {len(traces)} traces with {len(net['places'])} places and {len(net['transitions'])} transitions")


if __name__ == "__main__":
    main()
