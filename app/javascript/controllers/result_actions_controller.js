import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static values = { queryId: Number }

  // -- Save to DuckDB --
  async saveToDuckDB() {
    const name = prompt("Save result as:", `query_${this.queryIdValue}`)
    if (!name) return

    const data = await this.postJson("/results/save", {
      query_id: this.queryIdValue, name
    })
    if (data.name) {
      this.showToast(`Saved as "${data.name}" (${data.row_count} rows)`)
    }
  }

  // -- Export --
  async exportAs(event) {
    const format = event?.currentTarget?.dataset?.format || "csv"
    const url = `/results/export?query_id=${this.queryIdValue}&export_format=${format}`
    window.location.href = url
  }

  showExportMenu() {
    const formats = [
      { key: "csv", label: "CSV" },
      { key: "json", label: "JSON" },
      { key: "markdown", label: "Markdown" },
      { key: "insert", label: "INSERT statements" },
      { key: "ruby_hash", label: "Ruby hash array" },
      { key: "seeds", label: "Rails seeds" }
    ]

    const overlay = document.querySelector('[data-transient-menu-target="overlay"]')
    if (!overlay) return

    overlay.innerHTML = `
      <div class="fixed inset-0 z-40" onclick="this.parentElement.classList.add('hidden'); this.parentElement.innerHTML=''"></div>
      <div class="fixed bottom-12 left-1/2 -translate-x-1/2 z-50 bg-white border border-stone-200 rounded-lg shadow-xl p-3 min-w-[220px]">
        <div class="text-xs text-stone-500 font-semibold mb-2">Export As</div>
        <div class="space-y-0.5">
          ${formats.map(f => `
            <div class="flex items-center gap-3 px-2 py-1 rounded hover:bg-stone-100 cursor-pointer"
                 onclick="window.location.href='/results/export?query_id=${this.queryIdValue}&export_format=${f.key}'; this.closest('[data-transient-menu-target]').classList.add('hidden')">
              <span class="text-xs text-stone-700">${f.label}</span>
            </div>
          `).join("")}
        </div>
      </div>`
    overlay.classList.remove("hidden")
  }

  // -- Column Stats Popover --
  async showColumnStats(event) {
    const column = event?.currentTarget?.dataset?.column
    const name = `query_${this.queryIdValue}`
    if (!column) return

    try {
      // First ensure the result is saved
      await this.postJson("/results/save", { query_id: this.queryIdValue, name })

      const stats = await this.fetchJson(`/results/column_stats?name=${name}&column=${encodeURIComponent(column)}`)
      this.renderStatsPopover(stats, event.currentTarget)
    } catch (err) {
      console.error("Column stats error:", err)
    }
  }

  renderStatsPopover(stats, anchor) {
    const existing = document.getElementById("column-stats-popover")
    if (existing) existing.remove()

    const rect = anchor.getBoundingClientRect()
    const popover = document.createElement("div")
    popover.id = "column-stats-popover"
    popover.className = "fixed z-50 bg-white border border-stone-200 rounded-lg shadow-xl p-3 w-64"
    popover.style.left = `${rect.left}px`
    popover.style.top = `${rect.bottom + 4}px`

    popover.innerHTML = `
      <div class="flex items-center justify-between mb-2">
        <span class="text-xs font-semibold text-stone-700">${stats.column}</span>
        <button onclick="this.closest('#column-stats-popover').remove()" class="text-[10px] text-stone-400 hover:text-stone-600 cursor-pointer">close</button>
      </div>
      <div class="space-y-1 text-[11px]">
        <div class="flex justify-between"><span class="text-stone-500">Total</span><span class="text-stone-700">${stats.total_count}</span></div>
        <div class="flex justify-between"><span class="text-stone-500">Non-null</span><span class="text-stone-700">${stats.non_null_count}</span></div>
        <div class="flex justify-between"><span class="text-stone-500">Nulls</span><span class="text-stone-700">${stats.null_count}</span></div>
        <div class="flex justify-between"><span class="text-stone-500">Distinct</span><span class="text-stone-700">${stats.distinct_count}</span></div>
        <div class="flex justify-between"><span class="text-stone-500">Min</span><span class="text-stone-700 truncate max-w-[120px]">${stats.min_value || '—'}</span></div>
        <div class="flex justify-between"><span class="text-stone-500">Max</span><span class="text-stone-700 truncate max-w-[120px]">${stats.max_value || '—'}</span></div>
      </div>
      ${stats.top_values?.length ? `
        <div class="mt-2 pt-2 border-t border-stone-200">
          <div class="text-[10px] text-stone-400 mb-1">Top values</div>
          ${stats.top_values.slice(0, 5).map(v => `
            <div class="flex justify-between text-[10px]">
              <span class="text-stone-600 truncate max-w-[140px]">${v.value}</span>
              <span class="text-stone-400">${v.count}</span>
            </div>
          `).join("")}
        </div>
      ` : ''}
    `

    document.body.appendChild(popover)

    // Close on outside click
    const closeHandler = (e) => {
      if (!popover.contains(e.target) && e.target !== anchor) {
        popover.remove()
        document.removeEventListener("click", closeHandler)
      }
    }
    setTimeout(() => document.addEventListener("click", closeHandler), 0)
  }

  // -- Inline Chart --
  async showChart() {
    try {
      const data = await this.fetchJson(`/results/chart_data?query_id=${this.queryIdValue}`)
      if (data.type === "none") {
        this.showToast(data.message)
        return
      }
      this.renderChart(data)
    } catch (err) {
      console.error("Chart error:", err)
    }
  }

  renderChart(data) {
    const container = document.getElementById("results-container")
    if (!container) return

    // Create chart overlay
    const existing = document.getElementById("chart-overlay")
    if (existing) existing.remove()

    const overlay = document.createElement("div")
    overlay.id = "chart-overlay"
    overlay.className = "absolute inset-0 bg-white/95 z-10 flex flex-col p-4"
    overlay.innerHTML = `
      <div class="flex items-center justify-between mb-3">
        <span class="text-xs font-semibold text-stone-700">
          ${data.type === 'time_series' ? `${data.value_column} over ${data.label_column}` : `${data.y_column} vs ${data.x_column}`}
        </span>
        <button onclick="this.closest('#chart-overlay').remove()" class="text-xs text-stone-400 hover:text-stone-600 cursor-pointer">Close</button>
      </div>
      <canvas id="inline-chart" class="flex-1"></canvas>
    `
    container.style.position = "relative"
    container.appendChild(overlay)

    // Simple canvas chart (no Chart.js dependency)
    this.drawCanvasChart(document.getElementById("inline-chart"), data)
  }

  drawCanvasChart(canvas, data) {
    const ctx = canvas.getContext("2d")
    const w = canvas.width = canvas.offsetWidth
    const h = canvas.height = canvas.offsetHeight
    const padding = { top: 20, right: 20, bottom: 40, left: 60 }
    const plotW = w - padding.left - padding.right
    const plotH = h - padding.top - padding.bottom

    const values = data.values || data.y_values
    const labels = data.labels || data.x_values
    const minV = Math.min(...values.filter(v => v != null))
    const maxV = Math.max(...values.filter(v => v != null))
    const range = maxV - minV || 1

    // Background
    ctx.fillStyle = "#fafaf9"
    ctx.fillRect(0, 0, w, h)

    // Grid lines
    ctx.strokeStyle = "#e7e5e4"
    ctx.lineWidth = 0.5
    for (let i = 0; i <= 4; i++) {
      const y = padding.top + (plotH * i / 4)
      ctx.beginPath()
      ctx.moveTo(padding.left, y)
      ctx.lineTo(w - padding.right, y)
      ctx.stroke()

      ctx.fillStyle = "#a8a29e"
      ctx.font = "10px ui-monospace"
      ctx.textAlign = "right"
      const val = maxV - (range * i / 4)
      ctx.fillText(val.toFixed(1), padding.left - 6, y + 3)
    }

    // Data line
    ctx.strokeStyle = "#78716c"
    ctx.lineWidth = 1.5
    ctx.beginPath()
    values.forEach((v, i) => {
      if (v == null) return
      const x = padding.left + (i / (values.length - 1)) * plotW
      const y = padding.top + (1 - (v - minV) / range) * plotH
      if (i === 0) ctx.moveTo(x, y)
      else ctx.lineTo(x, y)
    })
    ctx.stroke()

    // Dots
    ctx.fillStyle = "#57534e"
    values.forEach((v, i) => {
      if (v == null) return
      const x = padding.left + (i / (values.length - 1)) * plotW
      const y = padding.top + (1 - (v - minV) / range) * plotH
      ctx.beginPath()
      ctx.arc(x, y, 2, 0, Math.PI * 2)
      ctx.fill()
    })
  }

  // -- Pivot --
  async showPivotDialog() {
    const name = `query_${this.queryIdValue}`
    // Save first
    await this.postJson("/results/save", { query_id: this.queryIdValue, name })

    const groupCol = prompt("Group by column:")
    if (!groupCol) return
    const pivotCol = prompt("Pivot on column:")
    if (!pivotCol) return
    const valueCol = prompt("Value column:")
    if (!valueCol) return
    const agg = prompt("Aggregation (SUM, COUNT, AVG, MIN, MAX):", "SUM")
    if (!agg) return

    try {
      const data = await this.postJson("/results/pivot", {
        name, group_col: groupCol, pivot_col: pivotCol,
        value_col: valueCol, agg
      })
      // Dispatch to render in grid
      this.dispatch("render-results", { detail: data })
    } catch (err) {
      console.error("Pivot error:", err)
    }
  }

  // -- Diff --
  async showDiffDialog() {
    const store = await this.fetchJson("/results/cached_list")
    if (store.length < 2) {
      this.showToast("Need at least 2 saved results to diff")
      return
    }

    const nameA = prompt(`Saved results: ${store.join(', ')}\n\nFirst result:`)
    if (!nameA) return
    const nameB = prompt("Second result:")
    if (!nameB) return

    try {
      const data = await this.postJson("/results/diff", { name_a: nameA, name_b: nameB })
      this.showToast(`Diff: ${data.only_in_a.length} only in A, ${data.only_in_b.length} only in B`)
    } catch (err) {
      console.error("Diff error:", err)
    }
  }

  // -- Helpers --
  showToast(message) {
    const toast = document.createElement("div")
    toast.className = "fixed bottom-4 right-4 z-50 bg-white border border-stone-200 rounded-lg shadow-lg px-4 py-2 text-xs text-stone-700"
    toast.textContent = message
    document.body.appendChild(toast)
    setTimeout(() => toast.remove(), 3000)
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

  async fetchJson(url) {
    const resp = await fetch(url)
    if (!resp.ok) throw new Error(`HTTP ${resp.status}`)
    return resp.json()
  }
}
