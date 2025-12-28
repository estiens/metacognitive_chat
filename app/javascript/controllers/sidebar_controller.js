import { Controller } from "@hotwired/stimulus"

/**
 * Sidebar Controller
 *
 * Handles the collapsible sidebar for navigation between conversations.
 * Features:
 * - Collapse/expand with smooth animation
 * - Keyboard shortcut (Cmd/Ctrl + B)
 * - State persistence via localStorage
 * - Mobile drawer behavior
 */
export default class extends Controller {
  static targets = ["sidebar", "overlay", "toggleIcon", "collapseHint"]
  static values = {
    collapsed: { type: Boolean, default: false },
    storageKey: { type: String, default: "sidebar-collapsed" }
  }

  connect() {
    // Load saved state from localStorage
    this.loadState()

    // Apply initial state
    this.applyState(false) // false = no animation on initial load

    // Bind keyboard shortcut
    this.handleKeydown = this.handleKeydown.bind(this)
    document.addEventListener("keydown", this.handleKeydown)

    // Handle window resize for mobile/desktop transitions
    this.handleResize = this.handleResize.bind(this)
    window.addEventListener("resize", this.handleResize)
  }

  disconnect() {
    document.removeEventListener("keydown", this.handleKeydown)
    window.removeEventListener("resize", this.handleResize)
  }

  // Toggle sidebar open/closed
  toggle() {
    this.collapsedValue = !this.collapsedValue
    this.saveState()
    this.applyState(true)
  }

  // Open sidebar (for mobile overlay clicks on trigger)
  open() {
    if (this.collapsedValue) {
      this.collapsedValue = false
      this.saveState()
      this.applyState(true)
    }
  }

  // Close sidebar
  close() {
    if (!this.collapsedValue) {
      this.collapsedValue = true
      this.saveState()
      this.applyState(true)
    }
  }

  // Close when clicking overlay (mobile)
  closeOnOverlay(event) {
    if (event.target === this.overlayTarget) {
      this.close()
    }
  }

  // Handle keyboard shortcuts
  handleKeydown(event) {
    // Cmd/Ctrl + B to toggle sidebar
    if ((event.metaKey || event.ctrlKey) && event.key === "b") {
      event.preventDefault()
      this.toggle()
    }

    // Escape to close on mobile
    if (event.key === "Escape" && !this.collapsedValue && this.isMobile()) {
      this.close()
    }
  }

  // Handle window resize
  handleResize() {
    // On desktop, always show sidebar if not collapsed
    // On mobile, sidebar becomes overlay/drawer
    this.applyState(false)
  }

  // Load state from localStorage
  loadState() {
    const stored = localStorage.getItem(this.storageKeyValue)
    if (stored !== null) {
      this.collapsedValue = stored === "true"
    } else {
      // Default: collapsed on mobile, expanded on desktop
      this.collapsedValue = this.isMobile()
    }
  }

  // Save state to localStorage
  saveState() {
    localStorage.setItem(this.storageKeyValue, this.collapsedValue.toString())
  }

  // Apply the current collapsed state to the DOM
  applyState(animate) {
    const sidebar = this.sidebarTarget
    const isMobile = this.isMobile()

    if (animate) {
      sidebar.classList.add("sidebar-animating")
    }

    if (this.collapsedValue) {
      // Collapsed state
      sidebar.classList.add("sidebar-collapsed")
      sidebar.classList.remove("sidebar-expanded")

      if (isMobile && this.hasOverlayTarget) {
        this.overlayTarget.classList.add("hidden")
        document.body.classList.remove("overflow-hidden")
      }

      // Update toggle icon
      if (this.hasToggleIconTarget) {
        this.toggleIconTarget.classList.remove("rotate-180")
      }
    } else {
      // Expanded state
      sidebar.classList.remove("sidebar-collapsed")
      sidebar.classList.add("sidebar-expanded")

      if (isMobile && this.hasOverlayTarget) {
        this.overlayTarget.classList.remove("hidden")
        document.body.classList.add("overflow-hidden")
      }

      // Update toggle icon
      if (this.hasToggleIconTarget) {
        this.toggleIconTarget.classList.add("rotate-180")
      }
    }

    // Update keyboard hint visibility
    if (this.hasCollapseHintTarget) {
      this.collapseHintTarget.classList.toggle("opacity-0", this.collapsedValue)
    }

    // Remove animation class after transition
    if (animate) {
      setTimeout(() => {
        sidebar.classList.remove("sidebar-animating")
      }, 300)
    }
  }

  // Check if we're on mobile viewport
  isMobile() {
    return window.innerWidth < 1024 // lg breakpoint
  }

  // Highlight current conversation in sidebar
  highlightCurrent(conversationId) {
    const items = this.element.querySelectorAll("[data-conversation-id]")
    items.forEach(item => {
      if (item.dataset.conversationId === conversationId.toString()) {
        item.classList.add("active")
      } else {
        item.classList.remove("active")
      }
    })
  }
}
