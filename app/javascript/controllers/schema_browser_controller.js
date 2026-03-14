import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["tree", "panel"]

  connect() {
    this.loadDatabases()
  }

  async loadDatabases() {
    try {
      const resp = await fetch("/schema/databases", {
        headers: { "Accept": "text/html" }
      })
      if (!resp.ok) throw new Error(`HTTP ${resp.status}`)
      const html = await resp.text()
      this.treeTarget.innerHTML = html
    } catch (err) {
      this.treeTarget.innerHTML =
        `<div class="px-3 py-2 text-[10px] text-red-600">Failed to load schema</div>`
      console.error("Schema browser load error:", err)
    }
  }

  insertColumn(event) {
    const column = event.currentTarget.dataset.column
    const monaco = this.findMonaco()
    if (monaco && column) {
      const editor = monaco.editor
      const selection = editor.getSelection()
      editor.executeEdits("schema-browser", [{
        range: selection,
        text: column,
        forceMoveMarkers: true
      }])
      editor.focus()
    }
  }

  async loadPartitions(event) {
    const { database, table } = event.currentTarget.dataset
    try {
      const resp = await fetch(`/schema/partitions?database=${database}&table=${table}`, {
        headers: { "Accept": "text/html" }
      })
      if (!resp.ok) throw new Error(`HTTP ${resp.status}`)
      const html = await resp.text()
      this.showPanel(html)
    } catch (err) {
      console.error("Partition load error:", err)
    }
  }

  async loadS3Stats(event) {
    const { database, table } = event.currentTarget.dataset
    try {
      const resp = await fetch(`/schema/s3_stats?database=${database}&table=${table}`)
      if (!resp.ok) throw new Error(`HTTP ${resp.status}`)
      const data = await resp.json()
      const sizeStr = this.humanSize(data.total_size_bytes)
      const html = `
        <div class="px-3 py-2 space-y-1">
          <div class="text-[10px] text-stone-500">S3 Location</div>
          <div class="text-[10px] text-stone-600 break-all">${data.location}</div>
          <div class="flex items-center gap-3 mt-1">
            <span class="text-[10px] text-stone-600">${data.file_count}${data.capped ? '+' : ''} files</span>
            <span class="text-[10px] text-stone-600">${sizeStr}</span>
          </div>
        </div>`
      this.showPanel(html)
    } catch (err) {
      console.error("S3 stats load error:", err)
    }
  }

  filterByPartition(event) {
    const values = event.currentTarget.dataset.partitionValues.split("/")
    const keys = event.currentTarget.dataset.partitionKeys.split(",")
    const conditions = keys.map((k, i) => `${k} = '${values[i]}'`).join(" AND ")

    const monaco = this.findMonaco()
    if (monaco) {
      const current = monaco.editor.getValue()
      // If there's a WHERE, add AND; otherwise add WHERE
      let newSql
      if (/WHERE/i.test(current)) {
        newSql = current.replace(/(WHERE\s+)/i, `$1${conditions} AND `)
      } else {
        newSql = current.replace(/;?\s*$/, `\nWHERE ${conditions}`)
      }
      monaco.editor.setValue(newSql)
      monaco.editor.focus()
    }
  }

  showPanel(html) {
    if (this.hasPanelTarget) {
      this.panelTarget.innerHTML = html
      this.panelTarget.classList.remove("hidden")
    }
  }

  findMonaco() {
    const el = document.querySelector('[data-controller~="monaco"]')
    if (el) {
      const app = window.Stimulus || this.application
      return app.getControllerForElementAndIdentifier(el, "monaco")
    }
    return null
  }

  humanSize(bytes) {
    if (bytes == null) return "—"
    const units = ["B", "KB", "MB", "GB", "TB"]
    let i = 0
    let size = bytes
    while (size >= 1024 && i < units.length - 1) { size /= 1024; i++ }
    return `${size.toFixed(1)} ${units[i]}`
  }
}
