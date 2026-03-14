import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  connect() {
    this.debounceTimer = null
    // Wait for Monaco to be ready, then register actions
    this.waitForMonaco()
  }

  waitForMonaco() {
    const monacoEl = document.querySelector('[data-controller~="monaco"]')
    if (!monacoEl) return

    const check = () => {
      const ctrl = this.application.getControllerForElementAndIdentifier(monacoEl, "monaco")
      if (ctrl?.editor) {
        this.monacoCtrl = ctrl
        this.registerActions()
        this.setupAnalysis()
      } else {
        setTimeout(check, 200)
      }
    }
    check()
  }

  registerActions() {
    const editor = this.monacoCtrl.editor

    editor.addAction({
      id: "expand-star",
      label: "Expand SELECT *",
      contextMenuGroupId: "sql-intelligence",
      contextMenuOrder: 1,
      run: () => this.expandStar()
    })

    editor.addAction({
      id: "extract-cte",
      label: "Extract to CTE",
      contextMenuGroupId: "sql-intelligence",
      contextMenuOrder: 2,
      precondition: "editorHasSelection",
      run: () => this.extractCte()
    })

    editor.addAction({
      id: "inline-cte",
      label: "Inline CTE",
      contextMenuGroupId: "sql-intelligence",
      contextMenuOrder: 3,
      run: () => this.inlineCte()
    })

    editor.addAction({
      id: "join-suggestions",
      label: "Suggest JOINs",
      contextMenuGroupId: "sql-intelligence",
      contextMenuOrder: 4,
      run: () => this.suggestJoins()
    })

    editor.addAction({
      id: "insert-temporal",
      label: "Insert Temporal Filter...",
      contextMenuGroupId: "sql-intelligence",
      contextMenuOrder: 5,
      run: () => this.showTemporalTemplates()
    })
  }

  setupAnalysis() {
    const editor = this.monacoCtrl.editor
    // Debounced analysis on content change
    editor.onDidChangeModelContent(() => {
      clearTimeout(this.debounceTimer)
      this.debounceTimer = setTimeout(() => this.analyzeContent(), 1500)
    })
  }

  async analyzeContent() {
    const sql = this.monacoCtrl.editor.getValue().trim()
    if (sql.length < 10) return

    const database = this.getDatabase()

    try {
      const [deadCols, typeWarnings] = await Promise.all([
        this.fetchJson("/sql/dead_columns", { sql }),
        this.fetchJson("/sql/type_warnings", { sql, database })
      ])

      this.showWarnings([...deadCols, ...typeWarnings])
    } catch (err) {
      // Silent - don't interrupt editing
    }
  }

  async expandStar() {
    const sql = this.monacoCtrl.editor.getValue()
    const database = this.getDatabase()
    const result = await this.fetchJson("/sql/expand_star", { sql, database })
    if (result.expanded) {
      this.monacoCtrl.editor.setValue(result.sql)
    }
  }

  async extractCte() {
    const editor = this.monacoCtrl.editor
    const selection = editor.getSelection()
    const model = editor.getModel()
    const startOffset = model.getOffsetAt(selection.getStartPosition())
    const endOffset = model.getOffsetAt(selection.getEndPosition())

    const result = await this.fetchJson("/sql/extract_cte", {
      sql: editor.getValue(),
      selection_start: startOffset,
      selection_end: endOffset
    })
    if (result.extracted) {
      editor.setValue(result.sql)
    }
  }

  async inlineCte() {
    const editor = this.monacoCtrl.editor
    const sql = editor.getValue()

    // Find CTE name at cursor or prompt
    const position = editor.getPosition()
    const word = editor.getModel().getWordAtPosition(position)
    if (!word) return

    const result = await this.fetchJson("/sql/inline_cte", {
      sql,
      cte_name: word.word
    })
    if (result.inlined) {
      editor.setValue(result.sql)
    }
  }

  async suggestJoins() {
    const sql = this.monacoCtrl.editor.getValue()
    const database = this.getDatabase()
    const suggestions = await this.fetchJson("/sql/join_suggestions", { sql, database })

    if (suggestions.length === 0) return

    // Insert the first suggestion at the end of FROM clause
    const joinClause = "\n" + suggestions.map(s => s.join_clause).join("\n")
    const editor = this.monacoCtrl.editor
    const current = editor.getValue()

    // Insert before WHERE, GROUP BY, ORDER BY, or at end
    const insertPoint = current.search(/\b(WHERE|GROUP\s+BY|ORDER\s+BY|LIMIT)\b/i)
    if (insertPoint > 0) {
      const newSql = current.slice(0, insertPoint) + joinClause + "\n" + current.slice(insertPoint)
      editor.setValue(newSql)
    } else {
      editor.setValue(current.replace(/;?\s*$/, joinClause + ";"))
    }
  }

  async showTemporalTemplates() {
    try {
      const resp = await fetch("/sql/temporal_templates")
      const templates = await resp.json()

      // Show in a simple dropdown-style overlay
      const editor = this.monacoCtrl.editor
      const items = templates.map(t => ({
        label: t.label,
        detail: t.template
      }))

      // Use Monaco's quick input
      const selected = await new Promise(resolve => {
        const quickInput = editor.createQuickInput?.() // Monaco doesn't have this directly
        // Fallback: just insert the first template or show via transient menu
        if (!quickInput) {
          // Insert at cursor position
          const selection = editor.getSelection()
          editor.executeEdits("temporal", [{
            range: selection,
            text: templates[0].template,
            forceMoveMarkers: true
          }])
          resolve(null)
          return
        }
      })
    } catch (err) {
      console.error("Temporal templates error:", err)
    }
  }

  showWarnings(warnings) {
    if (warnings.length === 0) {
      this.clearDecorations()
      return
    }

    // Show warnings in status area
    const warningEl = document.getElementById("sql-warnings")
    if (warningEl) {
      warningEl.innerHTML = warnings.map(w =>
        `<span class="text-amber-400 text-[10px]">${w.message || w.reason}</span>`
      ).join(" | ")
      warningEl.classList.remove("hidden")
    }
  }

  clearDecorations() {
    const warningEl = document.getElementById("sql-warnings")
    if (warningEl) {
      warningEl.innerHTML = ""
      warningEl.classList.add("hidden")
    }
  }

  getDatabase() {
    const input = document.querySelector('input[name="query[database]"]')
    return input?.value || "default"
  }

  async fetchJson(url, body) {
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
