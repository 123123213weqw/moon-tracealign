# Compatibility target

Finite traces are aligned to ordinary weighted place/transition Petri nets with an explicit initial and final marking. A product state contains the marking and consumed trace prefix. Synchronous, log-only and model-only moves have nonnegative integer costs. Invisible model moves have a configurable independent cost. A successful result reaches the exact final marking and consumes every event.

Search reports resource exhaustion separately from unreachable final states. It never discards an over-budget state and then claims optimality. Inhibitor, reset, colored and timed arcs have different semantics and are rejected by the JSON schema.
