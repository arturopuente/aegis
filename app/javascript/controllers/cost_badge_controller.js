import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static values = {
    scanThreshold: { type: Number, default: 1073741824 } // 1 GB
  }

  connect() {
    this.debounceTimer = null
    this.waitForMonaco()
  }

  disconnect() {
    clearTimeout(this.debounceTimer)
  }

  waitForMonaco() {
    const monacoEl = document.querySelector('[data-controller~="monaco"]')
    if (!monacoEl) return

    const check = () => {
      const ctrl = this.application.getControllerForElementAndIdentifier(monacoEl, "monaco")
      if (ctrl?.editor) {
        this.monacoCtrl = ctrl
        this.setupListener()
      } else {
        setTimeout(check, 200)
      }
    }
    check()
  }

  setupListener() {
    this.monacoCtrl.editor.onDidChangeModelContent(() => {
      clearTimeout(this.debounceTimer)
      this.debounceTimer = setTimeout(() => this.analyzeCost(), 2000)
    })
  }

  async analyzeCost() {
    const sql = this.monacoCtrl.editor.getValue().trim()
    if (sql.length < 10) {
      this.clearWarnings()
      return
    }

    const database = document.querySelector('input[name="query[database]"]')?.value || "default"

    try {
      const resp = await fetch("/cost/analyze", {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
          "X-CSRF-Token": document.querySelector('meta[name="csrf-token"]')?.content
        },
        body: JSON.stringify({ sql, database })
      })
      if (!resp.ok) return
      const data = await resp.json()
      this.displayWarnings(data.warnings)
    } catch (err) {
      // Silent
    }
  }

  displayWarnings(warnings) {
    const el = document.getElementById("cost-warnings")
    if (!el) return

    if (warnings.length === 0) {
      this.clearWarnings()
      return
    }

    const highSeverity = warnings.filter(w => w.severity === "high")
    const medSeverity = warnings.filter(w => w.severity === "medium")
    const infoSeverity = warnings.filter(w => w.severity === "info")

    const parts = []

    highSeverity.forEach(w => {
      parts.push(`<span class="text-red-600" title="${this.escapeHtml(w.suggestion || '')}">${this.escapeHtml(w.message)}</span>`)
    })

    medSeverity.forEach(w => {
      parts.push(`<span class="text-amber-600" title="${this.escapeHtml(w.suggestion || '')}">${this.escapeHtml(w.message)}</span>`)
    })

    infoSeverity.forEach(w => {
      parts.push(`<span class="text-blue-600">${this.escapeHtml(w.message)}</span>`)
    })

    el.innerHTML = parts.join('<span class="text-stone-300 mx-1">|</span>')
    el.classList.remove("hidden")

    // Hook into form submission for high severity warnings
    if (highSeverity.length > 0) {
      this.interceptSubmission(highSeverity)
    } else {
      this.removeInterception()
    }
  }

  clearWarnings() {
    const el = document.getElementById("cost-warnings")
    if (el) {
      el.innerHTML = ""
      el.classList.add("hidden")
    }
    this.removeInterception()
  }

  interceptSubmission(warnings) {
    const form = document.getElementById("query-form")
    if (!form || form._costIntercepted) return

    form._costIntercepted = true
    form._originalSubmit = form.onsubmit

    form.addEventListener("submit", this.confirmHandler = (event) => {
      if (form._skipCostCheck) {
        form._skipCostCheck = false
        return
      }

      event.preventDefault()
      const msg = warnings.map(w => w.message).join("\n\n")
      if (confirm(`Cost Warning:\n\n${msg}\n\nRun anyway?`)) {
        form._skipCostCheck = true
        form.requestSubmit()
      }
    })
  }

  removeInterception() {
    const form = document.getElementById("query-form")
    if (form && this.confirmHandler) {
      form.removeEventListener("submit", this.confirmHandler)
      form._costIntercepted = false
      this.confirmHandler = null
    }
  }

  escapeHtml(str) {
    const div = document.createElement("div")
    div.textContent = str
    return div.innerHTML
  }
}
