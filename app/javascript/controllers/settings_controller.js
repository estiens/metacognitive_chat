import { Controller } from "@hotwired/stimulus"

// Auto-save settings on change with range input support
export default class extends Controller {
  static targets = ["form", "status", "tempValue", "tempWarning", "topPValue"]
  static values = { debounce: { type: Number, default: 500 } }

  connect() {
    this.timeout = null
    this.retryCount = 0
    this.maxRetries = 3
  }

  disconnect() {
    if (this.timeout) clearTimeout(this.timeout)
  }

  // Called on select change, range change
  save() {
    this.submitForm()
  }

  // Called on textarea blur or with debounce
  saveDebounced() {
    if (this.timeout) clearTimeout(this.timeout)
    this.timeout = setTimeout(() => this.submitForm(), this.debounceValue)
  }

  // Handle temperature range input - updates display and warning
  updateTemperature(event) {
    const value = parseFloat(event.target.value)

    if (this.hasTempValueTarget) {
      this.tempValueTarget.textContent = value.toFixed(1)
    }

    if (this.hasTempWarningTarget) {
      this.tempWarningTarget.classList.toggle("hidden", value <= 1)
    }
  }

  // Handle Top P range input - updates display
  updateTopP(event) {
    const value = parseFloat(event.target.value)

    if (this.hasTopPValueTarget) {
      this.topPValueTarget.textContent = value.toFixed(2)
    }
  }

  async submitForm() {
    if (!this.hasFormTarget) return

    const form = this.formTarget
    const formData = new FormData(form)
    const token = document.querySelector('meta[name="csrf-token"]')?.content

    this.showStatus("Saving...")

    try {
      const response = await fetch(form.action, {
        method: 'PATCH',
        headers: {
          'X-CSRF-Token': token,
          'Accept': 'text/html'
        },
        body: formData
      })

      if (response.ok) {
        this.retryCount = 0
        this.showStatus("Saved", "success")
        setTimeout(() => this.hideStatus(), 2000)
      } else if (response.status === 422) {
        // Validation error
        const text = await response.text()
        this.showStatus(text || "Validation error", "error")
      } else if (response.status >= 500) {
        // Server error - retry
        this.handleServerError(response.status)
      } else {
        this.showStatus(`Error: ${response.status}`, "error")
      }
    } catch (error) {
      // Network error - could be offline
      console.error('[SettingsController] Save error:', error)
      if (error.name === 'TypeError' && error.message.includes('fetch')) {
        this.showStatus("Network error - check connection", "error")
      } else {
        this.showStatus("Failed to save", "error")
      }
    }
  }

  handleServerError(status) {
    if (this.retryCount < this.maxRetries) {
      this.retryCount++
      this.showStatus(`Retrying... (${this.retryCount}/${this.maxRetries})`, "info")
      setTimeout(() => this.submitForm(), 1000 * this.retryCount)
    } else {
      this.retryCount = 0
      this.showStatus(`Server error (${status})`, "error")
    }
  }

  showStatus(message, type = "info") {
    if (!this.hasStatusTarget) return

    const statusEl = this.statusTarget
    statusEl.textContent = message
    statusEl.classList.remove("hidden", "text-success", "text-error", "text-base-content/50")

    if (type === "success") {
      statusEl.classList.add("text-success")
    } else if (type === "error") {
      statusEl.classList.add("text-error")
    } else {
      statusEl.classList.add("text-base-content/50")
    }
  }

  hideStatus() {
    if (this.hasStatusTarget) {
      this.statusTarget.classList.add("hidden")
    }
  }
}
