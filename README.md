# aegis

A keyboard-driven porcelain for AWS Athena. Think Magit, but for your data lake.

Not a generic SQL client. A single-user power tool that treats Athena, Glue, and S3 as a living system to observe and manage. Every piece of visible state is actionable. Nothing is display-only.

## Stack

Rails 8, Turbo, Stimulus, Monaco editor, ag-Grid, DuckDB, SQLite. No React, no build step, no auth layer. Uses your default AWS credential chain.

## Setup

```
bundle install
bin/rails db:setup
```

You need AWS credentials configured (`~/.aws/credentials`, SSO, or environment variables) with access to Athena, Glue, and S3.

Optionally set an output location:

```
echo 'ATHENA_OUTPUT_LOCATION=s3://your-bucket/athena-output/' > .env
```

Then:

```
bin/dev
```

## What it does

**Query execution** — Monaco SQL editor with Cmd+Enter to run. Real-time status via Action Cable. Results in ag-Grid. Results cached locally in DuckDB for free re-querying.

**Status buffer** — Left sidebar shows running queries (with kill), pinned tables (with Glue freshness), and query history with cost/duration badges.

**Schema browser** — Right sidebar with a lazy-loading database/table/column tree. Storage format color-coded by cost tier (Parquet=green, CSV=red). Partition key display, partition projection detection, S3 file stats.

**Keyboard menus** — Magit-style transient menus: `q` (query), `t` (table), `r` (result), `w` (workgroup), `h` (history). Press the key, see the options, press a sub-key. `?` shows all bindings. `Cmd+K` opens a command palette.

**SQL intelligence** — Right-click menu in the editor for: expand `SELECT *`, extract/inline CTEs, suggest JOINs from Glue column matching, dead column detection, type coercion warnings, temporal filter templates. Auto-format with `Shift+Alt+F`.

**Cost awareness** — Partition filter warnings before execution, `SELECT *` savings estimates on columnar tables, query result reuse detection. Confirmation prompt for high-cost queries.

**EXPLAIN visualization** — Parse Trino EXPLAIN output into an SVG node graph. Side-by-side plan comparison with structural diff. CTE step-through debugger that runs individual CTEs and shows intermediate results.

**Result actions** — Export as CSV, JSON, Markdown, INSERT statements, Ruby hashes, or Rails seeds. Column stats popover (cardinality, nulls, min/max, top values). In-place pivot via DuckDB. Diff two result sets. One-click inline chart.

**Scratch chains** — Vertical sequence of queries, each step can reference previous results via DuckDB. Saveable, replayable, forkable.

**Operations dashboard** — Session browser showing all running queries in a workgroup with kill buttons. Gantt-style execution timeline. Table health checker (stale tables, expensive formats, partition count warnings).

**Saved queries** — Parameterized templates with `{{name}}` placeholders. Date parameters get date pickers, enums get dropdowns, numbers get number inputs. One-click re-execution with different parameter values.

## Keyboard shortcuts

| Key | Action |
|-----|--------|
| `Cmd+Enter` | Run query |
| `Shift+Alt+F` | Format SQL |
| `Cmd+K` | Command palette |
| `q` | Query menu |
| `t` | Table menu |
| `r` | Result menu |
| `w` | Workgroup menu |
| `h` | History menu |
| `?` | Show all keybindings |

Menus only activate outside the editor. Cmd/Ctrl/Alt combos always pass through to the browser.

## Tests

```
bin/rails test
```

## License

MIT
