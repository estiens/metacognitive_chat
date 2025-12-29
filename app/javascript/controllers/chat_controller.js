import { Controller } from "@hotwired/stimulus"
import { createConsumer } from "@rails/actioncable"
import NativeBridge from "../helpers/native_bridge"

// Chat states - single source of truth
const ChatState = {
  IDLE: 'idle',
  SENDING: 'sending',
  STREAMING: 'streaming',
  WAITING_DIRECTOR: 'waiting_director',
  ERROR: 'error'
}

export default class extends Controller {
  static targets = ["messages", "form", "input", "submit", "directorPanel", "toggleText", "statusContainer", "errorContainer"]
  static values = {
    conversationId: Number,
    state: { type: String, default: ChatState.IDLE }
  }

  connect() {
    this.scrollToBottom()
    this.subscribeToChannel()
    this.panelOpen = window.innerWidth >= 1024
    this.streamTimeout = null
    this.STREAM_TIMEOUT_MS = 60000
    this.MAX_RETRY_ATTEMPTS = 10
    this.RETRY_DELAY_MS = 50
  }

  disconnect() {
    if (this.subscription) {
      this.subscription.unsubscribe()
    }
    this.clearStreamTimeout()
  }

  // State machine
  get canSendMessage() {
    return this.stateValue === ChatState.IDLE
  }

  transition(newState) {
    const oldState = this.stateValue
    this.stateValue = newState
    this.onStateChange(oldState, newState)
  }

  onStateChange(oldState, newState) {
    switch (newState) {
      case ChatState.IDLE:
        this.enableInput()
        this.clearStreamTimeout()
        break
      case ChatState.SENDING:
      case ChatState.STREAMING:
        this.disableInput()
        break
      case ChatState.WAITING_DIRECTOR:
        this.disableInput()
        this.updateInputPlaceholder("Director analyzing...")
        break
      case ChatState.ERROR:
        this.enableInput()
        this.clearStreamTimeout()
        break
    }
  }

  // Timeout management - restarts on each chunk
  startStreamTimeout() {
    this.clearStreamTimeout()
    this.streamTimeout = setTimeout(() => {
      this.handleStreamTimeout()
    }, this.STREAM_TIMEOUT_MS)
  }

  clearStreamTimeout() {
    if (this.streamTimeout) {
      clearTimeout(this.streamTimeout)
      this.streamTimeout = null
    }
  }

  handleStreamTimeout() {
    this.streamTimeout = null
    this.transition(ChatState.ERROR)
    this.showError('Response timed out. Please try again.')
  }

  // ActionCable subscription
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
      case "parallel_chunk":
        this.handleParallelChunk(data)
        break
      case "parallel_status":
        this.handleParallelStatus(data)
        break
      case "parallel_complete":
        this.handleParallelComplete(data)
        break
      case "parallel_error":
        this.handleParallelError(data)
        break
      case "parallel_all_complete":
        this.handleParallelAllComplete()
        break
      case "director_enqueued":
        this.handleDirectorEnqueued()
        break
      case "director_started":
        this.handleDirectorStarted(data.snapshot_id)
        break
      case "director_completed":
        this.handleDirectorCompleted()
        break
      case "director_failed":
        this.handleDirectorFailed(data.message)
        break
      case "title_updated":
        this.handleTitleUpdated(data.title)
        break
      case "error":
        this.transition(ChatState.ERROR)
        this.showError(data.message, data.error_code)
        break
      case "chat_ready":
        this.transition(ChatState.IDLE)
        break
    }
  }

  // Chunk handling with retry logic for race conditions
  appendChunk(messageId, content, attempt = 0) {
    // Restart timeout on each chunk - stream is alive
    this.startStreamTimeout()

    // Transition to streaming on first chunk
    if (this.stateValue === ChatState.SENDING) {
      this.transition(ChatState.STREAMING)
    }

    // Try to find the real message element first, fall back to optimistic streaming_content
    let messageEl = document.getElementById(`message_${messageId}_content`)
    let isOptimistic = false

    if (!messageEl) {
      // Try the optimistic streaming element
      messageEl = document.getElementById('streaming_content')
      isOptimistic = true
    }

    if (!messageEl) {
      // Element not ready yet, retry
      if (attempt < this.MAX_RETRY_ATTEMPTS) {
        setTimeout(() => {
          this.appendChunk(messageId, content, attempt + 1)
        }, this.RETRY_DELAY_MS)
      } else {
        console.warn(`[ChatController] Could not find message element after ${attempt} attempts`)
      }
      return
    }

    const bubbleEl = messageEl.closest('[data-streaming]')

    // First chunk - replace "Thinking..." text
    if (bubbleEl?.dataset.streaming === 'true') {
      messageEl.textContent = content
      bubbleEl.removeAttribute('data-streaming')
      const loadingEl = bubbleEl.querySelector('.loading')
      if (loadingEl) loadingEl.remove()
    } else {
      messageEl.textContent += content
    }

    this.scrollToBottom()
  }

  // Complete message with retry logic
  completeMessage(messageId, content, attempt = 0) {
    this.clearStreamTimeout()

    // Try to find the real message element first, fall back to optimistic streaming_content
    let messageEl = document.getElementById(`message_${messageId}_content`)

    if (!messageEl) {
      messageEl = document.getElementById('streaming_content')
    }

    if (!messageEl) {
      if (attempt < this.MAX_RETRY_ATTEMPTS) {
        setTimeout(() => {
          this.completeMessage(messageId, content, attempt + 1)
        }, this.RETRY_DELAY_MS)
      } else {
        console.warn(`[ChatController] Could not find message element for completion after ${attempt} attempts`)
        this.transition(ChatState.IDLE)
      }
      return
    }

    messageEl.textContent = content

    // Update the ID so future operations can find it
    if (messageEl.id === 'streaming_content') {
      messageEl.id = `message_${messageId}_content`
      // Also update the parent container ID
      const thinkingIndicator = document.getElementById('thinking_indicator')
      if (thinkingIndicator) {
        thinkingIndicator.id = `message_${messageId}`
      }
    }

    const bubbleEl = messageEl.closest('[data-streaming]')
    if (bubbleEl) {
      bubbleEl.removeAttribute('data-streaming')
      const loadingEl = bubbleEl.querySelector('.loading')
      if (loadingEl) loadingEl.remove()
    }

    this.transition(ChatState.IDLE)
    this.scrollToBottom()
    NativeBridge.haptic('success')
  }

  // Parallel chat handlers
  handleParallelChunk(data) {
    // Restart timeout on each chunk
    this.startStreamTimeout()

    if (this.stateValue === ChatState.SENDING) {
      this.transition(ChatState.STREAMING)
    }

    const contentEl = document.getElementById(`parallel-content-${data.message_id}`)
    if (!contentEl) {
      console.warn(`[ChatController] Could not find parallel content element for ${data.message_id}`)
      return
    }

    // Replace "Thinking..." with actual content on first chunk
    if (contentEl.querySelector('.italic')) {
      contentEl.innerHTML = ''
    }

    // Append the chunk text
    contentEl.textContent = data.content
    this.scrollToBottom()
  }

  handleParallelStatus(data) {
    const loadingEl = document.getElementById(`parallel-loading-${data.message_id}`)
    if (loadingEl) {
      if (data.status === 'streaming') {
        loadingEl.classList.remove('hidden')
      }
    }
  }

  handleParallelComplete(data) {
    const contentEl = document.getElementById(`parallel-content-${data.message_id}`)
    if (contentEl) {
      contentEl.textContent = data.content
    }

    // Hide loading indicator
    const loadingEl = document.getElementById(`parallel-loading-${data.message_id}`)
    if (loadingEl) {
      loadingEl.classList.add('hidden')
    }
  }

  handleParallelError(data) {
    const contentEl = document.getElementById(`parallel-content-${data.message_id}`)
    if (contentEl) {
      contentEl.innerHTML = `<span class="text-error">Error: ${this.escapeHtml(data.error)}</span>`
    }

    const loadingEl = document.getElementById(`parallel-loading-${data.message_id}`)
    if (loadingEl) {
      loadingEl.classList.add('hidden')
    }
  }

  handleParallelAllComplete() {
    this.clearStreamTimeout()
    this.transition(ChatState.IDLE)
    this.scrollToBottom()
    NativeBridge.haptic('success')
  }

  // Memory (director) lifecycle handlers
  handleDirectorEnqueued() {
    this.transition(ChatState.WAITING_DIRECTOR)
    this.showDirectorStatus("Summarizing conversation...")
  }

  handleDirectorStarted(snapshotId) {
    this.transition(ChatState.WAITING_DIRECTOR)
    this.showDirectorStatus("Updating memory...")
  }

  handleDirectorCompleted() {
    this.hideDirectorStatus()
    this.transition(ChatState.IDLE)
    this.showStatus("Memory updated", "success")
    setTimeout(() => this.clearStatus(), 3000)
    this.refreshDirectorPanel()
  }

  handleDirectorFailed(message) {
    this.hideDirectorStatus()
    this.transition(ChatState.IDLE)
    this.showError(message || "Failed to update memory")
    this.refreshDirectorPanel()
  }

  // Title update handler
  handleTitleUpdated(newTitle) {
    if (!newTitle) return

    // Update the chat header title
    const headerTitle = document.querySelector('header h1')
    if (headerTitle) {
      headerTitle.textContent = newTitle
    }

    // Update the sidebar conversation link
    const sidebarLink = document.querySelector(`[data-conversation-id="${this.conversationIdValue}"] p.text-sm`)
    if (sidebarLink) {
      sidebarLink.textContent = newTitle
    }

    console.log('[ChatController] Title updated to:', newTitle)
  }

  // Status display methods
  showDirectorStatus(message) {
    const status = document.getElementById("director-status")
    if (!status) {
      const messagesContainer = this.messagesTarget.querySelector('.max-w-3xl')
      if (messagesContainer) {
        const statusHtml = `
          <div class="flex justify-start" id="director-status" role="status">
            <div class="chat chat-start">
              <div class="chat-bubble bg-base-300 text-base-content flex items-center gap-2">
                <span class="loading loading-dots loading-sm"></span>
                <span class="text-sm">${this.escapeHtml(message)}</span>
              </div>
            </div>
          </div>
        `
        messagesContainer.insertAdjacentHTML("beforeend", statusHtml)
        this.scrollToBottom()
      }
    } else {
      const textEl = status.querySelector('.text-sm')
      if (textEl) textEl.textContent = message
    }
  }

  hideDirectorStatus() {
    const status = document.getElementById("director-status")
    if (status) status.remove()
  }

  showStatus(message, type = "info") {
    if (!this.hasStatusContainerTarget) return

    const alertClass = type === "success" ? "alert-success" : "alert-info"
    this.statusContainerTarget.innerHTML = `
      <div class="alert ${alertClass} text-sm mb-2" role="status">
        <span>${this.escapeHtml(message)}</span>
      </div>
    `
  }

  clearStatus() {
    if (this.hasStatusContainerTarget) {
      this.statusContainerTarget.innerHTML = ""
    }
  }

  showError(message, errorCode = null) {
    if (!this.hasErrorContainerTarget) return

    this.errorContainerTarget.innerHTML = `
      <div class="alert alert-error text-sm mb-2" role="alert"
           data-controller="auto-dismiss" data-auto-dismiss-delay-value="10000">
        <svg class="w-5 h-5 flex-shrink-0" fill="none" stroke="currentColor" viewBox="0 0 24 24">
          <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M10 14l2-2m0 0l2-2m-2 2l-2-2m2 2l2 2m7-2a9 9 0 11-18 0 9 9 0 0118 0z" />
        </svg>
        <span class="flex-1">${this.escapeHtml(message)}</span>
        <button type="button" class="btn btn-ghost btn-xs btn-circle" data-action="click->auto-dismiss#dismiss" aria-label="Dismiss">
          <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
            <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M6 18L18 6M6 6l12 12" />
          </svg>
        </button>
      </div>
    `
    NativeBridge.haptic('error')
  }

  clearError() {
    if (this.hasErrorContainerTarget) {
      this.errorContainerTarget.innerHTML = ""
    }
  }

  escapeHtml(text) {
    const div = document.createElement('div')
    div.textContent = text
    return div.innerHTML
  }

  // Form submission - Stimulus takes full control
  sendMessage(event) {
    event.preventDefault() // Take control from Turbo

    if (!this.hasInputTarget || !this.hasFormTarget) return

    const content = this.inputTarget.value.trim()

    if (!content) return

    // State machine guards
    if (!this.canSendMessage) {
      return
    }

    // Transition to sending state
    this.transition(ChatState.SENDING)

    // Haptic feedback on send
    NativeBridge.haptic('light')

    // Clear any previous errors
    this.clearError()

    // Start timeout for stuck streams
    this.startStreamTimeout()

    // Optimistically show user message immediately
    this.appendOptimisticUserMessage(content)

    // Update message count in header
    this.incrementMessageCount()

    // Clear input immediately (we own form state now)
    this.inputTarget.value = ''

    // Submit via fetch with the captured content
    this.submitMessage(content)

    // Reset textarea height after sending
    this.resetTextareaHeight()

    this.scrollToBottom()
  }

  // Handle keydown for textarea - Enter sends, Shift+Enter adds newline
  handleKeydown(event) {
    if (event.key === 'Enter' && !event.shiftKey) {
      event.preventDefault()
      this.sendMessage(event)
    }
  }

  // Auto-resize textarea as user types
  autoResize(event) {
    const textarea = event.target
    // Reset height to auto to get the correct scrollHeight
    textarea.style.height = 'auto'
    // Set to scrollHeight to expand, respecting max-height from CSS
    textarea.style.height = `${textarea.scrollHeight}px`
  }

  // Reset textarea height after sending
  resetTextareaHeight() {
    if (this.hasInputTarget) {
      this.inputTarget.style.height = 'auto'
    }
  }

  // Optimistically render user message before server response
  appendOptimisticUserMessage(content) {
    const messagesContainer = document.getElementById('messages_list')
    if (!messagesContainer) return

    const tempId = `temp_${Date.now()}`
    const messageHtml = `
      <div id="${tempId}" class="animate-slide-in-right" data-optimistic="true">
        <div class="chat chat-end py-1">
          <div class="chat-image avatar">
            <div class="w-8 h-8 sm:w-10 sm:h-10 rounded-full bg-primary flex items-center justify-center">
              <svg class="w-4 h-4 sm:w-5 sm:h-5 text-primary-content" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M16 7a4 4 0 11-8 0 4 4 0 018 0zM12 14a7 7 0 00-7 7h14a7 7 0 00-7-7z" />
              </svg>
            </div>
          </div>
          <div class="chat-bubble chat-bubble-primary max-w-[85%] sm:max-w-[75%]">
            <div class="text-sm whitespace-pre-wrap break-words leading-relaxed">${this.escapeHtml(content)}</div>
          </div>
          <time class="chat-footer text-[11px] text-base-content/60 mt-0.5">now</time>
        </div>
      </div>
    `
    messagesContainer.insertAdjacentHTML('beforeend', messageHtml)

    // Also show thinking indicator
    const thinkingHtml = `
      <div id="thinking_indicator" class="animate-slide-in-left">
        <div class="chat chat-start py-1">
          <div class="chat-image avatar">
            <div class="w-8 h-8 sm:w-10 sm:h-10 rounded-full bg-gradient-to-br from-secondary/20 to-accent/20 flex items-center justify-center shadow-material-1">
              <svg class="w-4 h-4 sm:w-5 sm:h-5 text-secondary" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M9.663 17h4.673M12 3v1m6.364 1.636l-.707.707M21 12h-1M4 12H3m3.343-5.657l-.707-.707m2.828 9.9a5 5 0 117.072 0l-.548.547A3.374 3.374 0 0014 18.469V19a2 2 0 11-4 0v-.531c0-.895-.356-1.754-.988-2.386l-.548-.547z" />
              </svg>
            </div>
          </div>
          <div class="chat-header text-xs text-base-content/60 mb-0.5">Assistant</div>
          <div class="chat-bubble bg-base-100 text-base-content shadow-material-1 max-w-[85%] sm:max-w-[75%]" data-streaming="true">
            <div class="flex items-center gap-2">
              <span class="loading loading-dots loading-sm text-primary"></span>
              <span class="text-sm text-base-content/60" id="streaming_content">Thinking...</span>
            </div>
          </div>
          <div class="chat-footer text-[10px] text-base-content/40 mt-0.5">now</div>
        </div>
      </div>
    `
    messagesContainer.insertAdjacentHTML('beforeend', thinkingHtml)
  }

  // Submit message via fetch to ensure content is sent
  async submitMessage(content) {
    const form = this.formTarget
    const url = form.action
    const token = document.querySelector('meta[name="csrf-token"]')?.content

    try {
      const response = await fetch(url, {
        method: 'POST',
        headers: {
          'Content-Type': 'application/x-www-form-urlencoded',
          'Accept': 'text/vnd.turbo-stream.html',
          'X-CSRF-Token': token
        },
        body: new URLSearchParams({ content: content })
      })

      if (!response.ok) {
        throw new Error(`Server error: ${response.status}`)
      }

      // Server accepted the message - ActionCable will handle streaming chunks
      // We keep the optimistic UI and let ActionCable update it
      console.log('[ChatController] Message submitted successfully')

    } catch (error) {
      console.error('[ChatController] Submit error:', error)
      this.handleSubmitError(error.message)
    }
  }

  // Handle submission errors
  handleSubmitError(message) {
    // Remove optimistic UI
    document.querySelectorAll('[data-optimistic="true"]').forEach(el => el.remove())
    document.getElementById('thinking_indicator')?.remove()

    // Show error and reset state
    this.transition(ChatState.ERROR)
    this.showError(message || 'Failed to send message. Please try again.')
  }

  enableInput() {
    if (this.hasInputTarget) {
      this.inputTarget.disabled = false
      this.inputTarget.placeholder = "Type a message..."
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

  updateInputPlaceholder(text) {
    if (this.hasInputTarget) {
      this.inputTarget.placeholder = text
    }
  }

  scrollToBottom() {
    if (this.hasMessagesTarget) {
      requestAnimationFrame(() => {
        this.messagesTarget.scrollTop = this.messagesTarget.scrollHeight
      })
    }
  }

  // Update the message count in the header
  incrementMessageCount() {
    const countEl = document.getElementById('message-count')
    if (!countEl) return

    const currentCount = parseInt(countEl.dataset.count || '0', 10)
    const newCount = currentCount + 1
    countEl.dataset.count = newCount
    countEl.textContent = `${newCount} ${newCount === 1 ? 'message' : 'messages'}`
  }

  // Director panel - single panel, CSS handles responsive
  refreshDirectorPanel() {
    const frame = document.getElementById("director_panel")
    if (frame?.reload) {
      frame.reload()
    }
  }

  toggleDirectorPanel() {
    if (!this.hasDirectorPanelTarget) return

    const panel = this.directorPanelTarget
    this.panelOpen = !this.panelOpen

    if (this.panelOpen) {
      // Show panel - need both hidden removed AND lg:flex added for desktop
      panel.classList.remove("hidden", "lg:hidden")
      panel.classList.add("lg:flex")
      // On mobile, prevent background scroll
      if (window.innerWidth < 1024) {
        document.body.style.overflow = "hidden"
      }
      this.updateToggleText("Hide")
    } else {
      // Hide panel - add lg:hidden to override lg:flex on desktop
      panel.classList.add("hidden", "lg:hidden")
      panel.classList.remove("lg:flex")
      document.body.style.overflow = ""
      this.updateToggleText("Memory")
    }

    NativeBridge.haptic('light')
  }

  updateToggleText(text) {
    if (this.hasToggleTextTarget) {
      this.toggleTextTarget.textContent = text
    }
  }

  // Turbo Stream callback
  messagesTargetConnected() {
    this.scrollToBottom()
  }

  // Escape key closes panel
  closeOnEscape(event) {
    if (event.key === "Escape" && this.panelOpen) {
      this.toggleDirectorPanel()
    }
  }
}
