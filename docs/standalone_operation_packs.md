# Standalone Python operation-pack protocols

These are PyBench's exported compatibility APIs, not the current native
scworkbench pack-authoring route. Current scworkbench packs use the R-only
`scworkbench.operation_pack.current` contract. R-owned methods may invoke
Python scientific dependencies without activating a Python distribution pack.
The independent engine bridge uses `pybench-op-v2` and is separate again.

PyBench retains the following explicit discovery, activation, validation and
private-stage execution APIs for a compatible external issuer. Installation
and discovery are inert; activation imports trusted code. These APIs do not
create a current R-native operation, grant bundle authority or provide an
end-to-end issuer merely because their schemas validate.

| Python pack declaration | Entry-point group | Execution protocol | Public helper family |
| --- | --- | --- | --- |
| ABI2 | `scworkbench.operation_packs.v2` | `pybench-op-v3` | `discover_operation_pack_v2`, `activate_operation_pack_v2`, `validate_manifest_v2`, `execute_operation_pack_v3` |
| ABI3 | `scworkbench.operation_packs.v3` | `pybench-op-v4` | `discover_operation_pack_v3`, `activate_operation_pack_v3`, `validate_manifest_v3`, `execute_operation_pack_v4` |
| ABI4 graph | `scworkbench.operation_packs.v4` | `pybench-op-v5` | `discover_operation_pack_v4`, `activate_operation_pack_v4`, `validate_manifest_v4`, `execute_operation_pack_v5` |

Each protocol also exports matching request, receipt and Python runtime-sidecar
validators. Never relabel one request/manifest to select another protocol.
`scaffold_operation_pack()` still produces the standalone ABI3 reference;
its installed `sdk_authoring.md` documents that exported generator and callback
surface. Its fake-reader method test does not qualify native R integration.

## ABI2 declaration and protocol3 APIs

## Discovery and activation

A Python v2 distribution packages exactly one `operation-pack.json` and exactly
one matching entry point in `scworkbench.operation_packs.v2`. The manifest's
entry-point value has the form:

```text
scworkbench.operation_packs.v2:name=package.module:register
```

`discover_operation_pack_v2(path)` strictly parses and validates the installed
manifest, authenticates its distribution tree and entry-point metadata, and
computes canonical v2 identities. It does not import pack code or mutate the
active registry. `activate_operation_pack_v2(discovery)` repeats installed
source authentication, imports only the named callable, validates a complete
private candidate registry, and publishes it atomically in the current process.

The entry point returns `operation_pack_handlers_v2({...})`. Every manifest
operation has exactly one callable with this signature:

```python
def handler(readers, writers, params, context): ...
```

No v1 entry point can register through the v2 path, and no v2 request is
silently downgraded to `pybench-op-v2`.

## Manifest-owned operation declarations

ABI v2 operations may declare a language-neutral `public_interface`,
`parameter_bindings`, `dimension_policies`, `chunking`, and
`retained_parameters`. PyBench validates these fields during semantic
admission, before pack code is imported or handlers are registered. The
declarations are part of the canonical manifest and operation-definition
identities; changing one therefore changes the authenticated definition.

Public parameter types must agree with `params_schema`. Parameter bindings may
bind array-of-string selectors only to declared matrix inputs. The
`data_dependent_table_v1` dimension policy is closed to terminal
`feature_table` and `obs_table` outputs using `terminal_primitive_v1` storage.
Chunk declarations must reference a bound feature sequence, positive integer
chunk size, string adjustment method, matrix input, and dynamically sized
feature-table output. Retained-parameter projections must reference declared
inputs, parameters, outputs, and fields as required by their source type.

## V3 transport

`pybench-op-v3` accepts the shared transition-request v2 document plus the
core-created private stage. It validates the request, exact pack identity,
typed input and output closure, dependency preflight, and single-use capability
before dispatch. The capability lease has no clock field in the frozen shared
schema: stale/expired authority is represented by a mismatched lease,
checkpoint generation, session, run, source state, or capability identity.

Readers are named callables for the declared input kinds:

```text
read_matrix, read_space, read_space_2d, read_model_ref,
read_terminal_primitive, read_path_2d_family, read_space_path_family
```

`read_matrix(features=..., cells=...)` returns only the requested authenticated
rows and columns in caller-supplied order. For an operation with a chunk
declaration, PyBench requires the observed feature selections to equal the
declared sequence split into deterministic contiguous batches. A missing,
extra, repeated, reordered, empty, or oversized batch fails execution and
restores the private stage before a receipt is produced.

The writer object exposes only the granted methods:

```text
write_matrix, write_space, write_space_2d, write_model_ref,
write_terminal_primitive, write_path_2d_family, write_space_path_family,
request_cell_set_admission,
request_cell_set_family_admission
```

`request_cell_set_family_admission` writes one normalized, authenticated
`cell_set_family_admission` payload under the granted private
`registry_requests/<output-name>/payload.json` root. It accepts zero or more
named sets, canonicalizes names and member order against the authenticated
cell order, and records per-set membership plus family and source identities.
The family grant uses `[0, 0]` as a dimension sentinel; the receipt reports
actual set and member counts. `validate_receipt_v3(..., stage_root=...)`
independently compares its descriptor with the staged payload. PyBench does not
admit sets into the committed registry: scworkbench applies or rejects the
request only during promotion.

An ABI v2 operation may also declare an `authenticated_core_registry_snapshot`
read of kind `feature_set_registry`, bound to one declared matrix input and
optional namespace/set selector parameters. Core stages the complete
`scworkbench.feature_set_registry.snapshot.v1` value at
`registry_reads/<name>/payload.json`; PyBench checks the matrix and selector
bindings, ordered feature universe, metadata, stored membership ranks, payload
bytes, and scoped grant identities before dispatch. The closed
`read_feature_set_registry` reader takes no arguments, returns a private copy,
and must be called exactly once. The receipt records one matching observation;
the staged read is not an output mutation. PyBench has no bundle or registry
write authority through this reader.

The implementation supports every input kind, output tuple, and storage profile
accepted by the shared schemas. It independently verifies dimensions,
cell/feature/row order, semantic metadata, linked-space and model containment
evidence where those values are derivable from the projected payload. Ancestry
and allocation remain authenticated core-issued descriptor fields.

For a declared data-dependent table, core grants `[0, 0]` as a request-side
sentinel and PyBench records the staged payload's actual nonnegative dimensions
in the receipt. Concrete dimensions remain mandatory for every other output.

Writers create only canonical `payload.json` files below their granted relative
roots. Before returning, PyBench re-reads those bytes, checks output semantics,
audits every changed file and created directory, and validates a complete
receipt. Exceptions, invalid output closure, receipt faults, symlinks, and
undeclared mutations restore the exact pre-dispatch stage. A hard-killed Python
process cannot perform in-process cleanup; the core-owned subprocess boundary
therefore rejects the missing receipt and deletes the private generation.
Python never publishes or promotes results.

## Runtime evidence

The shared transition receipt contains the closed, language-neutral
`scworkbench.operation_pack.runtime.v2` attestation. PyBench also emits a
separate document validated by
`protocol/pybench-op-v3-python-runtime.schema.json`. That sidecar records:

- installed distribution identity;
- Python implementation, version, ABI, platform, and executable hash;
- backend;
- declared or undeclared seed status;
- CPU device descriptor.

For a chunk-declared operation, the sidecar also contains one closed
`chunk_observation`. It binds the request, execution capability, operation
definition, input descriptor, declared axis and parameter names, requested
chunk size, and the exact ordered matrix-reader batches and batch sizes. A
scoped observation identity covers those fields, and the enclosing runtime
identity covers the complete observation. Nonchunked operations omit the field.

`validate_python_runtime_sidecar_v3(sidecar, request, discovery, inputs)`
validates the closed schema and both identities, then independently reconstructs
the expected chunk schedule from the authenticated request and input projection.
A chunked success without evidence, evidence attached to a nonchunked
operation, or a sidecar substituted from another request is rejected.

Neither request, receipt, discovery record, nor sidecar contains an absolute
host path. Required and selected dependencies are probed without installation
or network access. Dynamic Python providers come only from authenticated input
metadata and must match the core-resolved dependency record before dispatch.

## CLI

The installed entry point is `pybench-operation-pack-v3`. It requires
`--manifest`, `--request`, `--stage-root`, `--receipt`, and `--python-runtime`.
Success writes the shared receipt and Python sidecar atomically. A handled
failure writes a schema-valid error receipt when request bindings are available.
Publication remains a separate scworkbench action.

## ABI4 graph declaration and protocol5 APIs

## Manifest declarations

A graph input declares `kind: graph`, `storage_profile: graph_sqlite_v1`,
`read_mode: bounded_partitions_v1`, `alignment: none` and a binding policy.
A graph output declares the same kind/profile, a binding policy, resource
budgets and an `axis_sources` array. `axis_sources: []` permits an unbound
graph. A nonempty array must explicitly name a declared source input:

- `retained_input_axis` selects the authenticated cell axis of a declared
  `cell_vector` or `cell_vector_family` input; `axis_kind` is `cell` and
  `source_binding_selector` is `null`.
- `retained_matrix_axis` selects the authenticated full `cell` or `feature`
  axis of a declared matrix input; `source_binding_selector` is `null`.
- `selected_graph_binding` selects an existing graph-input binding by fixed ID
  or by a required nonempty string parameter. The issued graph read grant must
  include that exact binding ID, including when its retained source is a
  matrix. No axis-only or implicit-first selection is allowed.

An issuer-authenticated `authorized_source_axes` grant supplies the exact retained source
snapshot, payload closure, axis content/order identities and transition. A pack
cannot make a new authority by self-hashing these fields. An issuer may supply
matrix-bound graph authority only after independently authenticating the
existing `scworkbench.content.matrix.fragment-tree.v2` identity, its producer
lineage, and the exact staged/publication source. The first route requires a promoted
matrix with a retained content-verified producer anchor.
An unpromoted session-produced matrix, even one named by `wb_ref_run`, is not
eligible for matrix binding before promotion. No new matrix certificate or
identity scheme is approved. A readable legacy path-only matrix without a
`fragment-tree.v2` content-verified producer anchor is not binding authority.
Unbound matrix-to-graph computation remains supported, but does not establish
authenticated matrix-bound mappings. PyBench can check the closed issued grant;
a compatible external issuer must verify native BPCells bytes, the R
serialization preimage, producer provenance and promotion state independently. The full retained axis
may be larger than a selected matrix input descriptor, and a binding may map
only a subset of that axis. Python must not equate the projected input's
dimensions or content identity with the full source authority.

For a declared bound output, the handler receives a deep-copied, path-free
`context["graph_source_axes"][output_name]` list. Each entry contains only
`input_name`, `source_binding_id`, `axis_kind`, `source_ref`,
`source_snapshot_identity`, `axis_content_identity`, `axis_order_identity` and
`axis_count`. Construct a binding value with the public helper, then pass it to
`GraphPrimitive` or emit its binding/mapping rows through `open_graph`:

```python
from pybench import graph_binding_from_source

source = context["graph_source_axes"]["result"][0]
binding = graph_binding_from_source(
    source, "cell_nodes", [{"node_id": "node_1", "axis_id": "cell_1"}],
)
```

The projection is not an authority handle. Editing it cannot change the
writer's independently retained grant; a mismatched emitted binding rejects.

## Handler example

This handler consumes all issued graph parts and emits an unbound copy plus a
one-row summary. It uses only the invocation-scoped public reader/writer
interfaces. No bundle path, SQL handle or artifact registry is exposed.

```python
def copy_graph_with_summary(readers, writers, params, context):
    source = iter(readers.read_graph_parts("source"))
    header = next(source)
    assert header["component"] == "header"
    graph = writers.open_graph("result", header["rows"][0])
    content_components = {
        "nodes", "edges", "incidences", "attribute_fields", "attribute_values",
    }
    try:
        for part in source:
            if part["component"] in content_components:
                graph.write_part(part["component"], part["rows"])
        observation = graph.finish()
    except BaseException:
        graph.abort()
        raise
    writers.write_terminal_primitive("summary", {
        "kind": "obs_table",
        "dimensions": [1, 1],
        "rows": [{"nodes": int(observation["component_counts"]["nodes"])}],
        "storage_profile": "terminal_primitive_v1",
        "meta": {},
    })
```

A compatible issuer must declare and grant both outputs in one atomic closure. The
reader is single-use and must be consumed through its final broker `end` call;
early termination produces no successful receipt. `write_part` accepts
nonempty bounded row arrays in fixed component order: `header` is supplied by
`open_graph`, then nodes, edges, incidences, attribute fields/values, bindings
and binding mappings. Skipping an empty component is allowed. Every part is
schema-checked, self-hashed, counted and chain-observed. `finish()` validates
topology, attributes, associations and exact canonical identities before
returning a compact observation. Python writes only the private staged
`graph.parts.ndjson` and `payload.json`; R independently audits/imports them
before any durable publication. The current native R pack executor does not
dispatch this standalone Python protocol.

For small graphs, `GraphPrimitive(content, bindings=...)` and
`writers.write_graph(name, graph)` offer a bounded convenience path. Use
`open_graph` for large graphs. The optional `pybench.graph_igraph` adapter
accepts only its documented lossless ordinary-edge subset; hyperedges, mixed
direction, unsupported attributes or structures reject instead of being
simplified. Native adapter conversion remains subject to materialization caps.

Resource budgets are decimal byte/row strings in the grant, not graph-validity
ceilings. The private writer enforces part rows/decoded bytes, staged bytes,
spill bytes, node/edge/incidence counts and attribute-field count. A complete
R publication gate must separately enforce published/WAL budgets and rollback
on any source mismatch, invalid receipt, undeclared mutation or fault.
Python counts the exact UTF-8 bytes of both `graph.parts.ndjson` and
`payload.json` against `max_staged_bytes` before sealing. Its discard-only
SQLite scratch uses no rollback journal, an admitted page-count cap, and
indexed ordered scans. Cache is capped at the lesser of 1 MiB and one quarter
of the issued `max_memory_bytes`; the writer verifies SQLite's actual PRAGMA
value. It reserves that cache plus eight decoded partitions and 64 KiB of
metadata within the working allowance across simultaneously open writers,
and releases the reservation on seal, abort or constructor failure.
`max_spill_bytes` includes the scratch DB and
live SQLite temp/journal file descriptors, checked before/after part commits
and at bounded scan intervals; missing Linux `/proc/self/fd` fails closed.
Those checkpoints are not a filesystem quota for transient bytes between
checks, so core independently audits the complete staged closure. A failed
part or seal closes and removes its owned scratch immediately. The
`max_memory_bytes` is an admission allowance for graph writer working data,
not a bound on total Python process RSS or arbitrary trusted pack code.
Physical RSS must be measured separately during qualification. A graph read grant has only
partition limits: the broker uses one bounded response through its shared
spool, but does not claim an aggregate read-side memory allowance or RSS
proof. `max_published_bytes` and
`max_wal_bytes` are core publication budgets, not Python writer guarantees.
