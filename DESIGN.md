# Athena Porcelain — Design Document

> "Magit for Athena" — a keyboard-driven, context-aware porcelain for AWS Athena that treats your data lake as a living system to observe and manage, not just an endpoint to send queries to.

## Philosophy

This is not a generic SQL client. It's a **porcelain** — a thoughtful interface layer that exposes the full power of Athena, Glue, and S3 without hiding complexity. Every piece of visible state is actionable. Nothing is display-only.

Core principles borrowed from Magit:

- **Transient menus with progressive disclosure** — operations are discoverable, never memorized
- **Context-aware keybindings** — the same key does different things based on cursor position
- **Status buffer as home screen** — everything at a glance, everything actionable
- **Buffers, not pages** — each view (results, schema, plan, history) is a live, manipulable object
- **Confirmation for destructive actions, instant for safe ones**

---

## Stack

| Layer | Choice | Rationale |
|-------|--------|-----------|
| Framework | Rails 8 (API + views) | Turbo morphing, Action Cable, Stimulus — no React, no build step |
| Real-time | Action Cable / SSE | Athena queries are async; push status updates as they progress |
| SQL Editor | Monaco (via CDN) | VS Code's editor, syntax highlighting, keybinding extensibility |
| Results Table | ag-Grid (Community) | Virtual scrolling for large result sets, server-side row model for pagination |
| Local Query Cache | DuckDB (via duckdb gem or CLI) | Re-query result sets locally without hitting Athena again |
| Persistence | SQLite | Query history, saved queries, pinned tables, user preferences |
| AWS | `aws-sdk-athena`, `aws-sdk-glue`, `aws-sdk-s3` | Default credential chain — no auth layer needed |
| JS Framework | Stimulus | Transient menus, keyboard navigation, command palette |
| HTML Updates | Turbo Frames + Turbo Streams + Morphing | Server-rendered HTML that feels like an SPA |

---

## Architecture

### Core Loop

1. User writes SQL in Monaco editor
2. Backend submits via `StartQueryExecution`
3. Action Cable pushes status updates (queued → planning → running → complete)
4. Backend fetches results via `GetQueryResults` (paginated)
5. Results render in ag-Grid via Turbo Stream
6. Results are cached locally in DuckDB for free re-querying

### Service Layer

```
app/services/
  athena/
    query_runner.rb        # Submit, poll, fetch results
    query_explainer.rb     # EXPLAIN wrapper, plan parsing
    query_rewriter.rb      # Generate semantically equivalent rewrites
    cost_estimator.rb      # Estimate scan cost from EXPLAIN
  glue/
    catalog_browser.rb     # Databases, tables, columns, partitions
    table_stats.rb         # Statistics, freshness, health indicators
    relationship_inferrer.rb  # Infer joins from column name patterns
  s3/
    path_resolver.rb       # Resolve table → S3 location, file stats
  duckdb/
    local_store.rb         # Cache result sets, enable local re-querying
```

### Channels

```
app/channels/
  query_status_channel.rb  # Push query execution state changes
  workgroup_channel.rb     # Live workgroup cost/query activity
```

### Stimulus Controllers

```
app/javascript/controllers/
  transient_menu_controller.rb   # Keyboard-triggered contextual menus
  command_palette_controller.rb  # Cmd+K fuzzy finder
  keybinding_controller.rb       # Global keyboard navigation
  section_fold_controller.rb     # TAB to fold/unfold sections
  monaco_controller.rb           # Editor integration + cursor tracking
  results_action_controller.rb   # Contextual actions on result cells/columns
  cost_badge_controller.rb       # Status bar cost tracking
```

---

## Build Order

### Phase 1: Core Query Runner
- [ ] Rails 8 app scaffold (SQLite, no React)
- [ ] AWS credential chain integration
- [ ] Athena query submission + polling via service object
- [ ] Action Cable channel for query status updates
- [ ] Monaco editor integration (CDN)
- [ ] Basic results rendering with ag-Grid
- [ ] Query history persistence in SQLite

### Phase 2: Status Buffer (Home Screen)
- [ ] Running queries with elapsed time + kill action
- [ ] Recent queries with cost + duration
- [ ] Workgroup selector + per-workgroup spend summary
- [ ] Pinned tables with freshness indicators (Glue `UpdateTime`)
- [ ] Status bar with running cost tally ("4.2 GB scanned today ~$0.02")

### Phase 3: Glue Schema Browser
- [ ] Database/table/column tree with section folding
- [ ] Partition key display + partition health (count, last added)
- [ ] Storage format indicators (Parquet/CSV/JSON) with cost color-coding
- [ ] Partition projection detection
- [ ] S3 path resolver (underlying location, file count, total size)
- [ ] Relationship inference from column name patterns + query history

### Phase 4: Transient Menu System
- [ ] `q` → Query actions (run, explain, CTAS, UNLOAD, parameterize, schedule)
- [ ] `t` → Table actions (describe, partitions, stats, repair, analyze)
- [ ] `r` → Result actions (pivot, export, materialize, diff, chart)
- [ ] `w` → Workgroup actions (switch, spend, running queries)
- [ ] Context-aware: action set changes based on cursor position
- [ ] `Cmd+K` command palette (fuzzy find tables, queries, schema objects)

### Phase 5: SQL Intelligence
- [ ] Expand `SELECT *` from Glue schema
- [ ] Automatic CTE extraction (highlight subquery → lift to WITH)
- [ ] CTE inlining (reverse)
- [ ] Smart JOIN completion from Glue column matching
- [ ] Dead column detection (SELECT columns unused in GROUP BY/ORDER BY/WHERE)
- [ ] Type coercion warnings (varchar partition key vs integer literal)
- [ ] Temporal query templates (last 7 days, this month, previous quarter)
- [ ] Regex-aware LIKE ↔ `regexp_like()` toggle

### Phase 6: Cost Awareness
- [ ] Inline partition filter warnings before execution
- [ ] Column selection cost savings estimate (Parquet scan reduction)
- [ ] Query result reuse detection (cached vs fresh scan badge)
- [ ] Background `EXPLAIN` as you type (debounced)
- [ ] TOAD-style rewrite suggestions — generate equivalent queries, compare EXPLAIN plans
- [ ] Confirmation prompt for queries exceeding scan threshold

### Phase 7: EXPLAIN Plan Visualization
- [ ] Parse Trino distributed plan from EXPLAIN output
- [ ] Render as node graph (scan → filter → join → aggregate)
- [ ] Estimated row counts at each stage
- [ ] Plan freeze + side-by-side comparison (diff two plans)
- [ ] CTE step-through debugger (run CTE-by-CTE, show intermediate results)

### Phase 8: Result Set Power Features
- [ ] DuckDB local caching — query `_last_result` or any named result
- [ ] In-place pivot / unpivot
- [ ] Column distribution stats (cardinality, nulls, min/max, top values) as popover
- [ ] Diff two result sets (row-level + cell-level)
- [ ] One-click inline chart (detect date + numeric columns)
- [ ] Copy as... (CSV, JSON, Markdown, INSERT statements, Ruby hash array, Rails seed file)
- [ ] Column-level lineage (trace back through joins/CTEs via EXPLAIN)

### Phase 9: Query Scratch Chains
- [ ] Vertical chain of queries (not tabs)
- [ ] Each query can reference results from the query above (via DuckDB)
- [ ] Whole chain saved and replayable as a unit
- [ ] Chain branching (fork from any point)

### Phase 10: Operations Dashboard
- [ ] Session browser — all running queries in workgroup, who submitted, kill button
- [ ] Query execution timeline (Gantt: queue → plan → execute phases)
- [ ] Scheduled query management (create, edit, pause, run history)
- [ ] Table health dashboard (stale stats, missing partitions, format mismatches)
- [ ] Cross-region catalog support (pin multiple regions, region badge per tab)

### Phase 11: Smart Parameterization
- [ ] Highlight value → "extract as parameter" → becomes UI control
- [ ] Date parameters render as date pickers
- [ ] Enum parameters render as dropdowns (populated from column distinct values)
- [ ] Parameter changes trigger Turbo morph of results only
- [ ] Save parameterized queries as reusable "mini-dashboards"

### Phase 12: AI-Assisted Features (Optional)
- [ ] Auto-generated one-line query summaries for history (Claude API)
- [ ] Natural language → SQL generation with schema context
- [ ] "Explain this query in plain English"
- [ ] "Suggest optimizations" with reasoning

---

## Keyboard Map (Draft)

### Global
| Key | Action |
|-----|--------|
| `Cmd+K` | Command palette |
| `Cmd+Enter` | Run query |
| `Cmd+Shift+Enter` | Explain query |
| `Tab` | Fold/unfold section |
| `n` / `p` | Next/previous section |
| `g` | Refresh current buffer |
| `?` | Show all keybindings for current context |

### Transient Menus (press key to open, then sub-key to act)
| Key | Menu | Sub-keys |
|-----|------|----------|
| `q` | Query | `r` run, `e` explain, `c` CTAS, `u` UNLOAD, `p` parameterize, `s` schedule |
| `t` | Table | `d` describe, `p` partitions, `s` stats, `r` repair, `a` analyze |
| `r` | Result | `p` pivot, `x` export, `m` materialize, `d` diff, `c` chart, `v` save to DuckDB |
| `w` | Workgroup | `s` switch, `$` spend, `l` list running, `k` kill query |
| `h` | History | `s` search, `f` filter by cost, `d` diff with current |

### Contextual (depends on cursor position)
| Context | `d` | `k` | `Enter` |
|---------|-----|-----|---------|
| Table name | Describe | — | Browse |
| Running query | Duplicate | Kill | View results |
| Result column | Distribution stats | — | Sort by |
| History entry | Diff with current | Delete | Re-run |
| Partition | — | — | Filter by |

---

## Data Model (SQLite)

```ruby
# db/migrate/

create_table :queries do |t|
  t.text :sql, null: false
  t.string :athena_query_id
  t.string :workgroup
  t.string :database
  t.string :status          # submitted, queued, running, succeeded, failed, cancelled
  t.bigint :bytes_scanned
  t.bigint :execution_time_ms
  t.boolean :result_reused, default: false
  t.text :error_message
  t.text :explain_plan
  t.string :auto_summary    # AI-generated one-liner
  t.string :chain_id        # links queries in a scratch chain
  t.integer :chain_position
  t.timestamps
end

create_table :saved_queries do |t|
  t.string :name, null: false
  t.text :sql, null: false
  t.string :database
  t.json :parameters        # [{name:, type:, default:}]
  t.string :tags, array: true
  t.timestamps
end

create_table :pinned_tables do |t|
  t.string :database, null: false
  t.string :table_name, null: false
  t.string :region
  t.integer :position
  t.timestamps
end

create_table :query_rewrites do |t|
  t.references :query, null: false
  t.text :rewritten_sql
  t.text :explain_plan
  t.bigint :estimated_bytes
  t.string :rewrite_strategy  # subquery_to_join, cte_to_inline, etc.
  t.timestamps
end
```

---

## Key Design Decisions

1. **Local-only by default.** Uses `~/.aws/credentials` or SSO. No auth layer, no user accounts, no deployment complexity. A single-user power tool.

2. **DuckDB as local query engine.** Result sets cached in DuckDB enable free re-querying, pivoting, and scratch chains without hitting Athena again. This is the key cost-saving architectural decision.

3. **No React.** Turbo morphing + Stimulus controllers. The transient menu system and keyboard navigation are Stimulus controllers. Results update via Turbo Streams. Schema browsing uses lazy-loaded Turbo Frames. Monaco is the only significant JS dependency.

4. **Cost as a first-class concept.** Every query shows bytes scanned and estimated cost. The status bar tracks daily spend. Partition filter warnings fire before execution. Column selection savings are estimated. This isn't a feature — it's the worldview.

5. **SQL as structure, not text.** Parsing queries (server-side or via tree-sitter WASM) enables CTE extraction, dead column detection, type warnings, smart completion, and rewrite suggestions. The editor understands what you wrote, not just that you wrote something.

6. **Progressive disclosure via Magit-style transients.** No menus, no toolbars, no right-click context menus. Keyboard-first with transient popups that teach you the available actions. Discoverable without being cluttered.

