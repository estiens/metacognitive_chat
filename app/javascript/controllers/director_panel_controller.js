import { Controller } from "@hotwired/stimulus"

// Director panel controller - no polling, updates come via ActionCable push
export default class extends Controller {
  static values = { conversationId: Number }

  connect() {
    // No polling - director updates are pushed via ActionCable
    // and the chat controller calls refreshDirectorPanel() when needed
  }

  disconnect() {
    // Nothing to clean up
  }

  // Manual refresh - called by chat controller after director completes
  refresh() {
    const frame = this.element.querySelector("turbo-frame")
    if (frame?.reload) {
      frame.reload()
    }
  }
}
