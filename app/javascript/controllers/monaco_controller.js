import { Controller } from "@hotwired/stimulus";

export default class extends Controller {
  static values = {
    formId: String,
    inputId: String,
  };

  connect() {
    this.initMonaco();
  }

  disconnect() {
    if (this.editor) {
      this.editor.dispose();
      this.editor = null;
    }
  }

  initMonaco() {
    if (!window.require) {
      setTimeout(() => this.initMonaco(), 100);
      return;
    }

    window.require.config({
      paths: {
        vs: "https://cdn.jsdelivr.net/npm/monaco-editor@0.52.2/min/vs",
      },
    });

    window.require(["vs/editor/editor.main"], () => {
      this.editor = monaco.editor.create(this.element, {
        value: "SELECT 1;",
        language: "sql",
        theme: "vs",
        fontFamily:
          "'Monaco', ui-monospace, SFMono-Regular, 'SF Mono', Menlo, monospace",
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
          horizontalScrollbarSize: 6,
        },
      });

      this.editor.onDidChangeModelContent(() => {
        this.syncToInput();
      });
      this.syncToInput();

      // Cmd+Enter to submit
      this.editor.addAction({
        id: "submit-query",
        label: "Run Query",
        keybindings: [monaco.KeyMod.CtrlCmd | monaco.KeyCode.Enter],
        run: () => {
          this.syncToInput();
          const form = document.getElementById(this.formIdValue);
          if (form) form.requestSubmit();
        },
      });

      // Shift+Alt+F to format
      this.editor.addAction({
        id: "format-sql",
        label: "Format SQL",
        keybindings: [
          monaco.KeyMod.Shift | monaco.KeyMod.Alt | monaco.KeyCode.KeyF,
        ],
        contextMenuGroupId: "1_modification",
        contextMenuOrder: 1,
        run: () => this.formatSQL(),
      });
    });
  }

  syncToInput() {
    const input = document.getElementById(this.inputIdValue);
    if (input && this.editor) {
      input.value = this.editor.getValue();
    }
  }

  setContent(sql) {
    if (this.editor) {
      this.editor.setValue(sql);
    }
  }

  async formatSQL() {
    const sql = this.editor.getValue();
    if (!sql.trim()) return;

    try {
      const resp = await fetch("/sql/format", {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
          "X-CSRF-Token": document.querySelector('meta[name="csrf-token"]')
            ?.content,
        },
        body: JSON.stringify({ sql }),
      });
      if (!resp.ok) return;
      const data = await resp.json();
      if (data.sql) {
        const pos = this.editor.getPosition();
        this.editor.setValue(data.sql);
        this.editor.setPosition(pos);
      }
    } catch (err) {
      console.error("Format error:", err);
    }
  }
}
