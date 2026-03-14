import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["sessions", "sessionCount", "health", "healthDb", "timeline"]
  static values = { workgroup: String }

  connect() {
    this.loadSessions()
  }

  async refresh() {
    await this.loadSessions()
  }

  async loadSessions() {
    try {
      const resp = await fetch(`/operations/sessions?workgroup=${this.workgroupValue}`)
      if (!resp.ok) throw new Error(`HTTP ${resp.status}`)
      const queries = await resp.json()
      this.renderSessions(queries)
    } catch (err) {
      this.sessionsTarget.innerHTML = `<span class="text-[10px] text-red-600">Failed to load</span>`
    }
  }

  renderSessions(queries) {
    this.sessionCountTarget.textContent = `${queries.length} running`

    if (queries.length === 0) {
      this.sessionsTarget.innerHTML = `<span class="text-[10px] text-stone-400">No running queries</span>`
      return
    }

    this.sessionsTarget.innerHTML = queries.map(q => `
      <div class="flex items-center gap-3 py-1.5 border-b border-stone-100 last:border-0 group">
        <span class="inline-block w-1.5 h-1.5 rounded-full bg-amber-500 animate-pulse shrink-0"></span>
        <div class="flex-1 min-w-0">
          <div class="text-xs text-stone-700 font-mono truncate">${this.escapeHtml(q.query)}</div>
          <div class="flex items-center gap-2 text-[10px] text-stone-400">
            <span>${q.database || 'default'}</span>
            ${q.bytes_scanned ? `<span>${(q.bytes_scanned / 1048576).toFixed(1)} MB</span>` : ''}
            ${q.submitted_at ? `<span>${new Date(q.submitted_at).toLocaleTimeString()}</span>` : ''}
          </div>
        </div>
        <div class="flex items-center gap-1 shrink-0 opacity-0 group-hover:opacity-100 transition-opacity">
          <button class="text-[10px] text-stone-400 hover:text-blue-600 cursor-pointer"
                  onclick="this.closest('[data-controller]').__stimulusController.showTimeline('${q.query_execution_id}')">timeline</button>
          <button class="text-[10px] text-red-500 hover:text-red-600 cursor-pointer"
                  onclick="this.closest('[data-controller]').__stimulusController.killQuery('${q.query_execution_id}')">kill</button>
        </div>
      </div>
    `).join("")

    // Store controller reference for inline onclick handlers
    this.element.__stimulusController = this
  }

  async killQuery(id) {
    if (!confirm("Kill this query?")) return
    try {
      await fetch("/operations/kill", {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
          "X-CSRF-Token": document.querySelector('meta[name="csrf-token"]')?.content
        },
        body: JSON.stringify({ query_execution_id: id })
      })
      await this.loadSessions()
    } catch (err) {
      console.error("Kill error:", err)
    }
  }

  async showTimeline(id) {
    try {
      const resp = await fetch(`/operations/timeline?query_execution_id=${id}`)
      if (!resp.ok) throw new Error(`HTTP ${resp.status}`)
      const data = await resp.json()
      this.renderTimeline(data)
    } catch (err) {
      this.timelineTarget.innerHTML = `<span class="text-[10px] text-red-600">Failed to load timeline</span>`
    }
  }

  renderTimeline(data) {
    const phases = data.timeline || []
    const totalMs = phases.reduce((sum, p) => sum + (p.duration_ms || 0), 0) || 1

    this.timelineTarget.innerHTML = `
      <div class="mb-2">
        <div class="text-xs text-stone-700 font-mono truncate mb-1">${this.escapeHtml(data.query?.substring(0, 120) || '')}</div>
        <div class="flex items-center gap-2 text-[10px] text-stone-400">
          <span>State: ${data.state}</span>
          ${data.bytes_scanned ? `<span>${(data.bytes_scanned / 1048576).toFixed(1)} MB scanned</span>` : ''}
        </div>
      </div>
      <div class="flex items-center h-6 rounded overflow-hidden border border-stone-200">
        ${phases.filter(p => p.duration_ms).map(p => {
          const pct = (p.duration_ms / totalMs) * 100
          const color = p.phase === 'queued' ? 'bg-stone-300' :
                        p.phase === 'planning' ? 'bg-amber-200' :
                        p.phase === 'executing' ? 'bg-emerald-200' : 'bg-stone-200'
          return `<div class="${color} h-full flex items-center justify-center" style="width:${Math.max(pct, 5)}%">
            <span class="text-[9px] text-stone-600 truncate px-1">${p.phase} ${(p.duration_ms / 1000).toFixed(1)}s</span>
          </div>`
        }).join('')}
      </div>
    `
  }

  async checkHealth() {
    const database = this.healthDbTarget.value || "default"
    this.healthTarget.innerHTML = `<span class="text-[10px] text-stone-400">Scanning...</span>`

    try {
      const resp = await fetch(`/operations/table_health?database=${database}`)
      if (!resp.ok) throw new Error(`HTTP ${resp.status}`)
      const issues = await resp.json()
      this.renderHealth(issues)
    } catch (err) {
      this.healthTarget.innerHTML = `<span class="text-[10px] text-red-600">Failed to check health</span>`
    }
  }

  renderHealth(issues) {
    if (issues.length === 0) {
      this.healthTarget.innerHTML = `<span class="text-[10px] text-emerald-600">All tables healthy</span>`
      return
    }

    this.healthTarget.innerHTML = issues.map(i => `
      <div class="flex items-start gap-2 py-1 border-b border-stone-100 last:border-0">
        <span class="inline-block w-1.5 h-1.5 mt-1 rounded-full shrink-0 ${
          i.severity === 'high' ? 'bg-red-500' : 'bg-amber-500'
        }"></span>
        <div>
          <div class="text-xs text-stone-700">${this.escapeHtml(i.table)}: ${this.escapeHtml(i.message)}</div>
          <div class="text-[10px] text-stone-400">${this.escapeHtml(i.detail)}</div>
        </div>
      </div>
    `).join("")
  }

  escapeHtml(s) {
    if (!s) return ""
    const d = document.createElement("div")
    d.textContent = s
    return d.innerHTML
  }
}
