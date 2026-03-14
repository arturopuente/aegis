import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static values = { startedAt: String }
  static targets = ["display"]

  connect() {
    this.update()
    this.timer = setInterval(() => this.update(), 1000)
  }

  disconnect() {
    if (this.timer) {
      clearInterval(this.timer)
      this.timer = null
    }
  }

  update() {
    if (!this.startedAtValue || !this.hasDisplayTarget) return
    const started = new Date(this.startedAtValue)
    const elapsed = Math.floor((Date.now() - started.getTime()) / 1000)

    if (elapsed < 60) {
      this.displayTarget.textContent = `${elapsed}s`
    } else {
      const min = Math.floor(elapsed / 60)
      const sec = elapsed % 60
      this.displayTarget.textContent = `${min}m ${sec}s`
    }
  }
}
