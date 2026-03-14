import { Controller } from "@hotwired/stimulus"
import { createGrid, ModuleRegistry, AllCommunityModule, themeAlpine } from "ag-grid-community"

ModuleRegistry.registerModules([AllCommunityModule])

export default class extends Controller {
  static targets = ["status", "results"]
  static values = { queryId: Number }

  connect() {
    this.gridApi = null
  }

  disconnect() {
    if (this.gridApi) {
      this.gridApi.destroy()
      this.gridApi = null
    }
  }

  async runCte(event) {
    const cteName = event.currentTarget.dataset.cteName
    this.statusTarget.textContent = `Running CTE: ${cteName}...`
    this.statusTarget.classList.remove("text-red-400")
    this.statusTarget.classList.add("text-amber-400")

    try {
      // Fetch the query's SQL and extract just this CTE
      const queryResp = await fetch(`/queries/${this.queryIdValue}.json`)
      if (!queryResp.ok) throw new Error(`HTTP ${queryResp.status}`)
      const query = await queryResp.json()

      // Build a standalone query for this CTE
      const sql = this.buildCteQuery(query.sql, cteName)

      // Submit the query
      const csrfToken = document.querySelector('meta[name="csrf-token"]')?.content
      const submitResp = await fetch("/queries", {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
          "X-CSRF-Token": csrfToken
        },
        body: JSON.stringify({ query: { sql, database: query.database, workgroup: query.workgroup } })
      })

      if (!submitResp.ok) throw new Error("Failed to submit query")

      // Poll for results
      const result = await submitResp.json()
      if (result.id) {
        await this.pollAndDisplay(result.id, cteName)
      }
    } catch (err) {
      this.statusTarget.textContent = `Error: ${err.message}`
      this.statusTarget.classList.add("text-red-400")
    }
  }

  buildCteQuery(fullSql, cteName) {
    // Extract all CTEs up to and including the target, then SELECT * FROM it
    const cteRegex = /WITH\s+([\s\S]+?)(?=\bSELECT\b(?!\s+\*))/i
    const match = fullSql.match(cteRegex)
    if (!match) return `SELECT 1 -- CTE not found: ${cteName}`

    const cteBlock = match[1]
    // Find all CTEs up to the target
    const ctes = []
    let found = false
    const singleCteRe = /(\w+)\s+AS\s*\(((?:[^()]*|\((?:[^()]*|\([^()]*\))*\))*)\)/gi
    let m
    while ((m = singleCteRe.exec(cteBlock)) !== null) {
      ctes.push({ name: m[1], body: m[0] })
      if (m[1] === cteName) { found = true; break }
    }

    if (!found) return `SELECT 1 -- CTE not found: ${cteName}`

    return `WITH ${ctes.map(c => c.body).join(",\n")}\nSELECT * FROM ${cteName} LIMIT 1000`
  }

  async pollAndDisplay(queryId, cteName) {
    // Poll until complete
    const maxAttempts = 120
    for (let i = 0; i < maxAttempts; i++) {
      await new Promise(r => setTimeout(r, 1000))
      const resp = await fetch(`/queries/${queryId}.json`)
      if (!resp.ok) continue
      const query = await resp.json()

      if (query.status === "succeeded") {
        this.statusTarget.textContent = `CTE '${cteName}' completed`
        this.statusTarget.classList.remove("text-amber-400")
        this.statusTarget.classList.add("text-emerald-400")
        await this.loadResults(queryId)
        return
      }
      if (["failed", "cancelled"].includes(query.status)) {
        this.statusTarget.textContent = `CTE '${cteName}' ${query.status}: ${query.error_message || ""}`
        this.statusTarget.classList.add("text-red-400")
        return
      }

      this.statusTarget.textContent = `Running CTE: ${cteName}... (${query.status})`
    }
  }

  async loadResults(queryId) {
    const resp = await fetch(`/queries/${queryId}/results.json`)
    if (!resp.ok) return
    const data = await resp.json()
    this.renderGrid(data)
  }

  renderGrid(data) {
    if (this.gridApi) { this.gridApi.destroy(); this.gridApi = null }

    const gridDiv = document.getElementById("cte-results-grid")
    if (!gridDiv) return

    const columnDefs = data.columns.map(col => ({
      field: col.name, headerName: col.name, sortable: true, filter: true, resizable: true
    }))

    const rowData = data.rows.map(row => {
      const obj = {}
      data.columns.forEach((col, i) => { obj[col.name] = row[i] })
      return obj
    })

    this.gridApi = createGrid(gridDiv, {
      columnDefs, rowData,
      theme: themeAlpine.withParams({
        backgroundColor: "#18181b", foregroundColor: "#e4e4e7",
        headerBackgroundColor: "#27272a", headerFontWeight: 600,
        headerTextColor: "#a1a1aa", borderColor: "#3f3f46",
        rowBorder: "#27272a", oddRowBackgroundColor: "#1c1c20",
      }),
      defaultColDef: { flex: 1, minWidth: 100 },
      animateRows: false, suppressCellFocus: true
    })
  }
}
