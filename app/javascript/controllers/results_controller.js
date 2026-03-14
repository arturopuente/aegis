import { Controller } from "@hotwired/stimulus"
import { createGrid, ModuleRegistry, AllCommunityModule, themeAlpine } from "ag-grid-community"

ModuleRegistry.registerModules([AllCommunityModule])

export default class extends Controller {
  connect() {
    this.gridApi = null
    // Listen for query completion
    document.addEventListener("query-status:complete", this.handleComplete)
  }

  disconnect() {
    document.removeEventListener("query-status:complete", this.handleComplete)
    if (this.gridApi) {
      this.gridApi.destroy()
      this.gridApi = null
    }
  }

  handleComplete = (event) => {
    const queryId = event.detail?.queryId
    if (!queryId) return
    this.loadResults(queryId)
  }

  async loadResults(queryId) {
    try {
      const resp = await fetch(`/queries/${queryId}/results.json`)
      if (!resp.ok) throw new Error(`HTTP ${resp.status}`)
      const data = await resp.json()
      this.renderGrid(data)
    } catch (err) {
      console.error("Failed to load results:", err)
    }
  }

  renderGrid(data) {
    if (this.gridApi) {
      this.gridApi.destroy()
      this.gridApi = null
    }

    const gridDiv = document.getElementById("results-grid")
    if (!gridDiv) return

    const columnDefs = data.columns.map((col) => ({
      field: col.name,
      headerName: col.name,
      sortable: true,
      filter: true,
      resizable: true
    }))

    const rowData = data.rows.map((row) => {
      const obj = {}
      data.columns.forEach((col, i) => {
        obj[col.name] = row[i]
      })
      return obj
    })

    this.gridApi = createGrid(gridDiv, {
      columnDefs,
      rowData,
      theme: themeAlpine.withParams({
        backgroundColor: "#18181b",
        foregroundColor: "#e4e4e7",
        headerBackgroundColor: "#27272a",
        headerFontWeight: 600,
        headerTextColor: "#a1a1aa",
        borderColor: "#3f3f46",
        rowBorder: "#27272a",
        oddRowBackgroundColor: "#1c1c20",
      }),
      defaultColDef: {
        flex: 1,
        minWidth: 100
      },
      animateRows: false,
      suppressCellFocus: true
    })
  }
}
