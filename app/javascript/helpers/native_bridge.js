// Native Bridge for Turbo Native communication
// Allows JavaScript to trigger native app features like haptics, alerts, share sheets

const NativeBridge = {
  // Check if we're in a native app
  isNativeApp() {
    return typeof window.nativeApp !== 'undefined'
  },

  // Send a message to the native app
  postMessage(action, data = {}) {
    if (!this.isNativeApp()) return false

    try {
      window.nativeApp.postMessage(JSON.stringify({ action, data }))
      return true
    } catch (e) {
      console.error('Native bridge error:', e)
      return false
    }
  },

  // Trigger haptic feedback
  haptic(type = 'light') {
    // Types: light, medium, heavy, success, warning, error
    return this.postMessage('hapticFeedback', { type })
  },

  // Show native alert
  alert(title, message, buttons = ['OK']) {
    if (!this.isNativeApp()) {
      window.alert(message)
      return
    }
    return this.postMessage('showAlert', { title, message, buttons })
  },

  // Show native share sheet
  share(text, url) {
    if (!this.isNativeApp()) {
      if (navigator.share) {
        navigator.share({ text, url })
      }
      return
    }
    return this.postMessage('share', { text, url })
  },

  // Refresh the native navigation bar
  refreshNavBar() {
    return this.postMessage('refreshNavBar')
  },

  // Set badge count (iOS)
  setBadge(count) {
    return this.postMessage('setBadge', { count })
  }
}

export default NativeBridge
