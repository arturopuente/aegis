import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static values = { database: String, tableName: String }
  static targets = ["freshness"]

  connect() {
    this.loadFreshness()
  }

  async loadFreshness() {
    if (!this.hasFreshnessTarget) return

    try {
      const resp = await fetch(`/pinned_tables/freshness?database=${encodeURIComponent(this.databaseValue)}&table_name=${encodeURIComponent(this.tableNameValue)}`)
      if (!resp.ok) return
      const data = await resp.json()

      if (data.update_time) {
        const updated = new Date(data.update_time)
        const ago = this.timeAgo(updated)
        this.freshnessTarget.textContent = ago
        this.freshnessTarget.title = `Updated: ${updated.toLocaleString()}`

        // Color-code staleness
        const hours = (Date.now() - updated.getTime()) / (1000 * 60 * 60)
        if (hours > 48) {
          this.freshnessTarget.classList.add("text-red-500")
        } else if (hours > 24) {
          this.freshnessTarget.classList.add("text-amber-500")
        } else {
          this.freshnessTarget.classList.add("text-emerald-600")
        }
      }

      if (data.storage_format) {
        this.freshnessTarget.textContent = `${data.storage_format} · ${this.freshnessTarget.textContent}`
      }
    } catch (e) {
      // silently ignore
    }
  }

  timeAgo(date) {
    const seconds = Math.floor((Date.now() - date.getTime()) / 1000)
    if (seconds < 60) return "just now"
    const minutes = Math.floor(seconds / 60)
    if (minutes < 60) return `${minutes}m ago`
    const hours = Math.floor(minutes / 60)
    if (hours < 24) return `${hours}h ago`
    const days = Math.floor(hours / 24)
    return `${days}d ago`
  }
}
