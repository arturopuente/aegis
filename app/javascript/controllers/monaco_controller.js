import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static values = {
    formId: String,
    inputId: String
  }

  connect() {
    this.initMonaco()
  }

  disconnect() {
    if (this.editor) {
      this.editor.dispose()
      this.editor = null
    }
  }

  initMonaco() {
    if (!window.require) {
      // Monaco loader not ready yet, retry
      setTimeout(() => this.initMonaco(), 100)
      return
    }

    window.require.config({
      paths: { vs: "https://cdn.jsdelivr.net/npm/monaco-editor@0.52.2/min/vs" }
    })

    window.require(["vs/editor/editor.main"], () => {
      this.editor = monaco.editor.create(this.element, {
        value: "SELECT 1;",
        language: "sql",
        theme: "vs-dark",
        fontFamily: "'Monaco', ui-monospace, SFMono-Regular, 'SF Mono', Menlo, monospace",
        fontSize: 16,
        lineHeight: 24,
        minimap: { enabled: false },
        scrollBeyondLastLine: false,
        automaticLayout: true,
        padding: { top: 12, bottom: 12 },
        renderLineHighlight: "gutter",
        overviewRulerLanes: 0,
        hideCursorInOverviewRuler: true,
        overviewRulerBorder: false,
        scrollbar: {
          verticalScrollbarSize: 6,
          horizontalScrollbarSize: 6
        }
      })

      // Sync content to hidden input on change
      this.editor.onDidChangeModelContent(() => {
        this.syncToInput()
      })
      this.syncToInput()

      // Cmd+Enter to submit
      this.editor.addAction({
        id: "submit-query",
        label: "Run Query",
        keybindings: [monaco.KeyMod.CtrlCmd | monaco.KeyCode.Enter],
        run: () => {
          this.syncToInput()
          const form = document.getElementById(this.formIdValue)
          if (form) form.requestSubmit()
        }
      })
    })
  }

  syncToInput() {
    const input = document.getElementById(this.inputIdValue)
    if (input && this.editor) {
      input.value = this.editor.getValue()
    }
  }

  setContent(sql) {
    if (this.editor) {
      this.editor.setValue(sql)
    }
  }
}
