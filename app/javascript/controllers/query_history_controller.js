import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  loadQuery(event) {
    const sql = event.params.sql
    if (!sql) return

    // Find the Monaco controller instance and set content
    const monacoEl = document.getElementById("monaco-editor")
    if (monacoEl) {
      const monacoController = this.application.getControllerForElementAndIdentifier(monacoEl, "monaco")
      if (monacoController) {
        monacoController.setContent(sql)
      }
    }
  }
}
