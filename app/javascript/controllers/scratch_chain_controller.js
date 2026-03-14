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
  static targets = ["steps", "editor", "results"]
  static values = { chainId: Number }

  connect() {
    this.grids = {}
  }

  disconnect() {
    Object.values(this.grids).forEach(g => g.destroy())
  }

  async addStep() {
    const sql = this.editorTarget.value.trim()
    if (!sql) return

    try {
      const resp = await this.postJson(`/scratch_chains/${this.chainIdValue}/add_step`, { sql })
      this.editorTarget.value = ""
      this.appendStepUI(resp)
    } catch (err) {
      console.error("Add step error:", err)
    }
  }

  async runStep(event) {
    const stepId = event.currentTarget.dataset.stepId
    const statusEl = event.currentTarget.closest("[data-step]").querySelector("[data-step-status]")
    statusEl.textContent = "running..."
    statusEl.className = "text-[10px] text-amber-600"

    try {
      const resp = await this.postJson(
        `/scratch_chains/${this.chainIdValue}/run_step`,
        { step_id: stepId }
      )
      await this.pollStep(resp.query_id, stepId, statusEl)
    } catch (err) {
      statusEl.textContent = "failed"
      statusEl.className = "text-[10px] text-red-600"
    }
  }

  async pollStep(queryId, stepId, statusEl) {
    for (let i = 0; i < 120; i++) {
      await new Promise(r => setTimeout(r, 1000))
      const resp = await fetch(`/queries/${queryId}.json`)
      if (!resp.ok) continue
      const query = await resp.json()

      if (query.status === "succeeded") {
        statusEl.textContent = "succeeded"
        statusEl.className = "text-[10px] text-emerald-600"
        await this.loadStepResults(queryId, stepId)
        return
      }
      if (["failed", "cancelled"].includes(query.status)) {
        statusEl.textContent = query.status
        statusEl.className = "text-[10px] text-red-600"
        return
      }
    }
  }

  async loadStepResults(queryId, stepId) {
    const resp = await fetch(`/queries/${queryId}/results.json`)
    if (!resp.ok) return
    const data = await resp.json()

    const gridDiv = document.getElementById(`step-results-${stepId}`)
    if (!gridDiv) return

    if (this.grids[stepId]) { this.grids[stepId].destroy() }

    const columnDefs = data.columns.map(col => ({
      field: col.name, headerName: col.name, sortable: true, filter: true, resizable: true
    }))
    const rowData = data.rows.map(row => {
      const obj = {}
      data.columns.forEach((col, i) => { obj[col.name] = row[i] })
      return obj
    })

    gridDiv.style.height = `${Math.min(300, 40 + rowData.length * 28)}px`
    this.grids[stepId] = createGrid(gridDiv, {
      columnDefs, rowData, theme: GRID_THEME,
      defaultColDef: { flex: 1, minWidth: 80 },
      animateRows: false, suppressCellFocus: true
    })
  }

  async runAll() {
    try {
      const resp = await this.postJson(`/scratch_chains/${this.chainIdValue}/replay`, {})
      this.showToast(`Replaying ${resp.steps.length} steps...`)
    } catch (err) {
      console.error("Replay error:", err)
    }
  }

  async forkAt(event) {
    const position = event.currentTarget.dataset.position
    try {
      const resp = await this.postJson(`/scratch_chains/${this.chainIdValue}/fork`, { position })
      window.location.href = `/scratch_chains/${resp.id}`
    } catch (err) {
      console.error("Fork error:", err)
    }
  }

  appendStepUI(step) {
    const html = `
      <div class="border border-stone-200 rounded-lg p-3 space-y-2" data-step="${step.id}">
        <div class="flex items-center justify-between">
          <span class="text-xs text-stone-500">Step ${step.position}</span>
          <div class="flex items-center gap-2">
            <span data-step-status class="text-[10px] text-stone-400">${step.status}</span>
            <button class="text-[10px] text-stone-500 hover:text-emerald-600 cursor-pointer"
                    data-action="click->scratch-chain#runStep"
                    data-step-id="${step.id}">Run</button>
            <button class="text-[10px] text-stone-500 hover:text-stone-700 cursor-pointer"
                    data-action="click->scratch-chain#forkAt"
                    data-position="${step.position}">Fork</button>
          </div>
        </div>
        <pre class="text-xs text-stone-700 font-mono bg-stone-50 rounded p-2 overflow-x-auto">${this.escapeHtml(step.sql)}</pre>
        <div id="step-results-${step.id}"></div>
      </div>`
    this.stepsTarget.insertAdjacentHTML("beforeend", html)
  }

  showToast(msg) {
    const t = document.createElement("div")
    t.className = "fixed bottom-4 right-4 z-50 bg-white border border-stone-200 rounded-lg shadow-lg px-4 py-2 text-xs text-stone-700"
    t.textContent = msg
    document.body.appendChild(t)
    setTimeout(() => t.remove(), 3000)
  }

  escapeHtml(s) {
    const d = document.createElement("div")
    d.textContent = s
    return d.innerHTML
  }

  async postJson(url, body) {
    const resp = await fetch(url, {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        "X-CSRF-Token": document.querySelector('meta[name="csrf-token"]')?.content
      },
      body: JSON.stringify(body)
    })
    if (!resp.ok) throw new Error(`HTTP ${resp.status}`)
    return resp.json()
  }
}
