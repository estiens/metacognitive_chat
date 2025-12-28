import { Controller } from "@hotwired/stimulus"

// Handles toggling between Director Chat and Parallel Chat options
export default class extends Controller {
  static targets = ["directorOptions", "parallelOptions", "directorCard", "parallelCard"]

  connect() {
    // Use requestAnimationFrame to ensure targets are connected before applying styles
    requestAnimationFrame(() => {
      const checked = this.element.querySelector('input[name="conversation[conversation_type]"]:checked')
      if (checked) {
        this.updateVisibility(checked.value)
        this.updateCardStyles(checked.value)
      }
    })
  }

  select(event) {
    const type = event.params.value
    if (!type) return

    // Check the corresponding radio button
    const radio = this.element.querySelector(`input[name="conversation[conversation_type]"][value="${type}"]`)
    if (radio) radio.checked = true

    this.updateVisibility(type)
    this.updateCardStyles(type)
  }

  updateVisibility(type) {
    if (this.hasDirectorOptionsTarget) {
      this.directorOptionsTarget.classList.toggle('hidden', type !== 'director')
    }
    if (this.hasParallelOptionsTarget) {
      this.parallelOptionsTarget.classList.toggle('hidden', type !== 'parallel')
    }
  }

  updateCardStyles(type) {
    // Director card styling
    if (this.hasDirectorCardTarget) {
      if (type === 'director') {
        this.directorCardTarget.classList.add('ring-2', 'ring-primary', 'bg-primary/10')
        this.directorCardTarget.classList.remove('bg-base-200')
      } else {
        this.directorCardTarget.classList.remove('ring-2', 'ring-primary', 'bg-primary/10')
        this.directorCardTarget.classList.add('bg-base-200')
      }
    }

    // Parallel card styling
    if (this.hasParallelCardTarget) {
      if (type === 'parallel') {
        this.parallelCardTarget.classList.add('ring-2', 'ring-secondary', 'bg-secondary/10')
        this.parallelCardTarget.classList.remove('bg-base-200')
      } else {
        this.parallelCardTarget.classList.remove('ring-2', 'ring-secondary', 'bg-secondary/10')
        this.parallelCardTarget.classList.add('bg-base-200')
      }
    }
  }
}
