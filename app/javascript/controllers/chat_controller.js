import { Controller } from "@hotwired/stimulus"
import { createConsumer } from "@rails/actioncable"

export default class extends Controller {
  static targets = ["messages", "form", "input", "submit", "directorPanel", "toggleText"]
  static values = { conversationId: Number }

  connect() {
    this.scrollToBottom()
    this.subscribeToChannel()
  }

  disconnect() {
    if (this.subscription) {
      this.subscription.unsubscribe()
    }
  }

  subscribeToChannel() {
    if (!this.hasConversationIdValue) return

    const consumer = createConsumer()
    this.subscription = consumer.subscriptions.create(
      { channel: "ChatChannel", conversation_id: this.conversationIdValue },
      {
        received: (data) => this.handleBroadcast(data)
      }
    )
  }

  handleBroadcast(data) {
    switch (data.type) {
      case "chunk":
        this.appendChunk(data.message_id, data.content)
        break
      case "complete":
        this.completeMessage(data.message_id, data.content)
        break
      case "director_started":
        this.showDirectorStatus()
        break
      case "director_completed":
        this.hideDirectorStatus()
        this.enableInput()
        break
    }
  }

  appendChunk(messageId, content) {
    const messageEl = document.getElementById(`message_${messageId}_content`)
    if (messageEl) {
      messageEl.textContent += content
      this.scrollToBottom()
    }
  }

  completeMessage(messageId, content) {
    const messageEl = document.getElementById(`message_${messageId}_content`)
    if (messageEl) {
      messageEl.textContent = content
    }
    this.enableInput()
    this.scrollToBottom()
  }

  showDirectorStatus() {
    const status = document.getElementById("director-status")
    if (!status) {
      const messagesEl = this.messagesTarget
      const statusHtml = `
        <div class="flex items-center gap-2 text-yellow-600 text-sm" id="director-status">
          <svg class="animate-spin h-4 w-4" viewBox="0 0 24 24">
            <circle class="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" stroke-width="4" fill="none"/>
            <path class="opacity-75" fill="currentColor" d="M4 12a8 8 0 018-8V0C5.373 0 0 5.373 0 12h4z"/>
          </svg>
          Director processing context...
        </div>
      `
      messagesEl.insertAdjacentHTML("beforeend", statusHtml)
    }
  }

  hideDirectorStatus() {
    const status = document.getElementById("director-status")
    if (status) {
      status.remove()
    }
  }

  sendMessage(event) {
    const input = this.inputTarget
    const content = input.value.trim()
    
    if (!content) {
      event.preventDefault()
      return
    }

    // Disable while sending
    this.disableInput()

    // Clear input after a brief delay (after Turbo submits)
    setTimeout(() => {
      input.value = ""
      this.scrollToBottom()
    }, 100)
  }

  enableInput() {
    if (this.hasInputTarget) {
      this.inputTarget.disabled = false
      this.inputTarget.focus()
    }
    if (this.hasSubmitTarget) {
      this.submitTarget.disabled = false
    }
  }

  disableInput() {
    if (this.hasInputTarget) {
      this.inputTarget.disabled = true
    }
    if (this.hasSubmitTarget) {
      this.submitTarget.disabled = true
    }
  }

  scrollToBottom() {
    if (this.hasMessagesTarget) {
      this.messagesTarget.scrollTop = this.messagesTarget.scrollHeight
    }
  }

  toggleDirectorPanel() {
    if (this.hasDirectorPanelTarget) {
      const panel = this.directorPanelTarget
      const isHidden = panel.classList.contains("hidden")
      
      if (isHidden) {
        panel.classList.remove("hidden")
        if (this.hasToggleTextTarget) {
          this.toggleTextTarget.textContent = "Hide Director"
        }
      } else {
        panel.classList.add("hidden")
        if (this.hasToggleTextTarget) {
          this.toggleTextTarget.textContent = "Show Director"
        }
      }
    }
  }

  // Called when new messages are added via Turbo Stream
  messagesTargetConnected() {
    this.scrollToBottom()
  }
}
