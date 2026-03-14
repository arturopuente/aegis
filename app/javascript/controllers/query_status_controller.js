import { Controller } from "@hotwired/stimulus"
import { createConsumer } from "@rails/actioncable"

const consumer = createConsumer()

export default class extends Controller {
  static values = { queryId: Number }

  connect() {
    if (this.queryIdValue) {
      this.subscribe()
    }
  }

  disconnect() {
    this.unsubscribe()
  }

  queryIdValueChanged(newId, oldId) {
    if (oldId) this.unsubscribe()
    if (newId) this.subscribe()
  }

  subscribe() {
    this.subscription = consumer.subscriptions.create(
      { channel: "QueryStatusChannel", query_id: this.queryIdValue },
      {
        received: (data) => this.handleUpdate(data)
      }
    )
  }

  unsubscribe() {
    if (this.subscription) {
      this.subscription.unsubscribe()
      this.subscription = null
    }
  }

  handleUpdate(data) {
    const statusEl = document.getElementById("status-text")
    const bytesEl = document.getElementById("status-bytes")
    const costEl = document.getElementById("status-cost")
    const durationEl = document.getElementById("status-duration")
    const errorEl = document.getElementById("status-error")

    if (statusEl) {
      const label = data.status.charAt(0).toUpperCase() + data.status.slice(1)
      statusEl.textContent = label
    }

    if (data.bytes_scanned != null && bytesEl) {
      const mb = (data.bytes_scanned / (1024 * 1024)).toFixed(1)
      bytesEl.textContent = `${mb} MB scanned`
      bytesEl.classList.remove("hidden")
    }

    if (data.cost_estimate != null && costEl) {
      costEl.textContent = `$${data.cost_estimate}`
      costEl.classList.remove("hidden")
    }

    if (data.execution_time_ms != null && durationEl) {
      const sec = (data.execution_time_ms / 1000).toFixed(1)
      durationEl.textContent = `${sec}s`
      durationEl.classList.remove("hidden")
    }

    if (data.error_message && errorEl) {
      errorEl.textContent = data.error_message
      errorEl.classList.remove("hidden")
    }

    if (data.terminal) {
      this.unsubscribe()

      if (data.status === "succeeded") {
        this.dispatch("complete", { detail: { queryId: this.queryIdValue } })
      }
    }
  }
}
