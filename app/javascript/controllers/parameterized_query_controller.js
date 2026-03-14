import { Controller } from "@hotwired/stimulus"
import { createGrid, ModuleRegistry, AllCommunityModule, themeAlpine } from "ag-grid-community"

ModuleRegistry.registerModules([AllCommunityModule])

const GRID_THEME = themeAlpine.withParams({
  backgroundColor: "#fafaf9", foregroundColor: "#292524",
  headerBackgroundColor: "#f5f5f4", headerFontWeight: 600,
  headerTextColor: "#57534e", borderColor: "#e7e5e4",
  rowBorder: "#f5f5f4", oddRowBackgroundColor: "#f5f5f2",
})

export default class extends Controller {
  static targets = ["param", "preview", "status", "results"]
  static values = { id: Number }

  connect() {
    this.gridApi = null
    // Update preview when params change
    this.paramTargets.forEach(input => {
      input.addEventListener("change", () => this.updatePreview())
    })
  }

  disconnect() {
    if (this.gridApi) { this.gridApi.destroy(); this.gridApi = null }
  }

  getParamValues() {
    const values = {}
    this.paramTargets.forEach(input => {
      values[input.dataset.paramName] = input.value
    })
    return values
  }

  async updatePreview() {
    try {
      const resp = await fetch(`/saved_queries/${this.idValue}.json`)
      const sq = await resp.json()

      let rendered = sq.sql
      const values = this.getParamValues()
      for (const [name, value] of Object.entries(values)) {
        rendered = rendered.replaceAll(`{{${name}}}`, value)
      }
      this.previewTarget.textContent = rendered
    } catch (err) {
      // Silent
    }
  }

  async run() {
    const values = this.getParamValues()
    this.statusTarget.textContent = "Submitting..."
    this.statusTarget.className = "px-3 py-1 text-[10px] text-amber-600 shrink-0"

    try {
      const resp = await fetch(`/saved_queries/${this.idValue}/run`, {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
          "X-CSRF-Token": document.querySelector('meta[name="csrf-token"]')?.content
        },
        body: JSON.stringify({ values })
      })
      if (!resp.ok) throw new Error(`HTTP ${resp.status}`)
      const data = await resp.json()
      await this.pollAndDisplay(data.query_id)
    } catch (err) {
      this.statusTarget.textContent = `Error: ${err.message}`
      this.statusTarget.className = "px-3 py-1 text-[10px] text-red-600 shrink-0"
    }
  }

  async pollAndDisplay(queryId) {
    for (let i = 0; i < 120; i++) {
      await new Promise(r => setTimeout(r, 1000))
      const resp = await fetch(`/queries/${queryId}.json`)
      if (!resp.ok) continue
      const query = await resp.json()

      if (query.status === "succeeded") {
        this.statusTarget.textContent = `Completed (${(query.execution_time_ms / 1000).toFixed(1)}s)`
        this.statusTarget.className = "px-3 py-1 text-[10px] text-emerald-600 shrink-0"
        await this.loadResults(queryId)
        return
      }
      if (["failed", "cancelled"].includes(query.status)) {
        this.statusTarget.textContent = `${query.status}: ${query.error_message || ''}`
        this.statusTarget.className = "px-3 py-1 text-[10px] text-red-600 shrink-0"
        return
      }
      this.statusTarget.textContent = `Running... (${query.status})`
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

    const gridDiv = document.getElementById("saved-query-results-grid")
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
      columnDefs, rowData, theme: GRID_THEME,
      defaultColDef: { flex: 1, minWidth: 100 },
      animateRows: false, suppressCellFocus: true
    })
  }
}
