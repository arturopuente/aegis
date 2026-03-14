import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["content", "arrow", "lazyContent"]
  static values = { url: String, loaded: { type: Boolean, default: false } }

  toggle() {
    const content = this.contentTarget
    const isHidden = content.classList.contains("hidden")

    if (isHidden) {
      content.classList.remove("hidden")
      this.arrowTarget.style.transform = "rotate(90deg)"
      if (this.urlValue && !this.loadedValue) {
        this.loadContent()
      }
    } else {
      content.classList.add("hidden")
      this.arrowTarget.style.transform = ""
    }
  }

  async loadContent() {
    try {
      const resp = await fetch(this.urlValue, {
        headers: { "Accept": "text/html" }
      })
      if (!resp.ok) throw new Error(`HTTP ${resp.status}`)
      const html = await resp.text()
      this.lazyContentTarget.innerHTML = html
      this.loadedValue = true
    } catch (err) {
      this.lazyContentTarget.innerHTML =
        `<span class="text-[10px] text-red-400 px-3">Failed to load</span>`
      console.error("Section fold load error:", err)
    }
  }
}
