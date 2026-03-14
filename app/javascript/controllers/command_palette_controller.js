import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["modal", "input", "results"]

  connect() {
    this.handleKeydown = this.onKeydown.bind(this)
    this.selectedIndex = -1
    this.items = []
    document.addEventListener("keydown", this.handleKeydown)
  }

  disconnect() {
    document.removeEventListener("keydown", this.handleKeydown)
  }

  onKeydown(event) {
    // Cmd/Ctrl+K opens palette
    if ((event.metaKey || event.ctrlKey) && event.key === "k") {
      event.preventDefault()
      this.open()
      return
    }

    if (!this.isOpen) return

    if (event.key === "Escape") {
      event.preventDefault()
      this.close()
    } else if (event.key === "ArrowDown") {
      event.preventDefault()
      this.moveSelection(1)
    } else if (event.key === "ArrowUp") {
      event.preventDefault()
      this.moveSelection(-1)
    } else if (event.key === "Enter") {
      event.preventDefault()
      this.executeSelected()
    }
  }

  open() {
    this.isOpen = true
    this.modalTarget.classList.remove("hidden")
    this.inputTarget.value = ""
    this.inputTarget.focus()
    this.selectedIndex = -1
    this.items = []
    this.resultsTarget.innerHTML = ""
  }

  close() {
    this.isOpen = false
    this.modalTarget.classList.add("hidden")
    this.inputTarget.value = ""
    this.resultsTarget.innerHTML = ""
  }

  async search() {
    const q = this.inputTarget.value.trim()
    if (q.length < 1) {
      this.resultsTarget.innerHTML = ""
      this.items = []
      return
    }

    try {
      const resp = await fetch(`/command_palette/search?q=${encodeURIComponent(q)}`)
      if (!resp.ok) throw new Error(`HTTP ${resp.status}`)
      this.items = await resp.json()
      this.selectedIndex = this.items.length > 0 ? 0 : -1
      this.renderResults()
    } catch (err) {
      console.error("Command palette search error:", err)
    }
  }

  renderResults() {
    this.resultsTarget.innerHTML = this.items.map((item, i) => `
      <div class="flex items-center gap-3 px-3 py-1.5 cursor-pointer transition-colors
                  ${i === this.selectedIndex ? 'bg-zinc-700' : 'hover:bg-zinc-800'}"
           data-action="click->command-palette#selectItem"
           data-index="${i}">
        <span class="text-[9px] px-1 rounded
          ${item.type === 'table' ? 'text-blue-400 bg-blue-400/10' :
            item.type === 'query' ? 'text-emerald-400 bg-emerald-400/10' :
            item.type === 'column' ? 'text-amber-400 bg-amber-400/10' :
            'text-zinc-500 bg-zinc-500/10'}">${item.type}</span>
        <span class="text-xs text-zinc-300 flex-1 truncate">${item.label}</span>
        <span class="text-[10px] text-zinc-600 truncate max-w-[200px]">${item.detail || ''}</span>
      </div>
    `).join("")
  }

  moveSelection(delta) {
    if (this.items.length === 0) return
    this.selectedIndex = Math.max(0, Math.min(this.items.length - 1, this.selectedIndex + delta))
    this.renderResults()
  }

  selectItem(event) {
    const index = parseInt(event.currentTarget.dataset.index)
    this.selectedIndex = index
    this.executeSelected()
  }

  executeSelected() {
    if (this.selectedIndex < 0 || this.selectedIndex >= this.items.length) return
    const item = this.items[this.selectedIndex]
    this.close()
    this.handleAction(item)
  }

  handleAction(item) {
    const monaco = this.findMonaco()

    switch (item.type) {
      case "table":
        if (monaco) {
          const current = monaco.editor.getValue().trim()
          if (!current || current === "SELECT 1;") {
            monaco.editor.setValue(`SELECT * FROM ${item.action} LIMIT 100;`)
          } else {
            // Insert at cursor
            const selection = monaco.editor.getSelection()
            monaco.editor.executeEdits("command-palette", [{
              range: selection,
              text: item.action,
              forceMoveMarkers: true
            }])
          }
          monaco.editor.focus()
        }
        break
      case "query":
        if (monaco) {
          monaco.editor.setValue(item.action)
          monaco.editor.focus()
        }
        break
      case "column":
        if (monaco) {
          const selection = monaco.editor.getSelection()
          monaco.editor.executeEdits("command-palette", [{
            range: selection,
            text: item.action,
            forceMoveMarkers: true
          }])
          monaco.editor.focus()
        }
        break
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
}
