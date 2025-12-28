import { Controller } from "@hotwired/stimulus"

// Handles toggling between Director Chat and Parallel Chat options
export default class extends Controller {
  static targets = ["directorOptions", "parallelOptions"]

  connect() {
    // Set initial state based on checked radio
    const checked = this.element.querySelector('input[name="conversation[conversation_type]"]:checked')
    if (checked) {
      this.updateVisibility(checked.value)
    }
  }

  toggle(event) {
    this.updateVisibility(event.target.value)
  }

  updateVisibility(type) {
    if (this.hasDirectorOptionsTarget) {
      this.directorOptionsTarget.classList.toggle('hidden', type !== 'director')
    }
    if (this.hasParallelOptionsTarget) {
      this.parallelOptionsTarget.classList.toggle('hidden', type !== 'parallel')
    }
  }
}
