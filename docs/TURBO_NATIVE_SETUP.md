# Turbo Native Setup Guide

This guide covers setting up iOS and Android native wrappers for MetaCognitive Chat.

## Path Configuration

Configuration files are served from:
- iOS: `/configurations/ios_v1.json`
- Android: `/configurations/android_v1.json`

### Navigation Contexts

| Pattern | Context | Behavior |
|---------|---------|----------|
| `/`, `/conversations` | default | Normal navigation |
| `/conversations/:id` | default | Chat view with pull-to-refresh |
| `/conversations/new` | modal | Sheet presentation |
| `/*/settings`, `/*/edit` | modal | Sheet presentation |

## iOS Setup (Turbo iOS)

### 1. Create New Xcode Project

```bash
# Create iOS project directory
mkdir -p ios/MetaCognitiveChat
cd ios/MetaCognitiveChat
```

### 2. Add Turbo iOS Package

In Xcode: File → Add Packages → `https://github.com/hotwired/turbo-ios`

### 3. SceneDelegate.swift

```swift
import UIKit
import Turbo

class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    private lazy var navigationController = UINavigationController()

    private lazy var pathConfiguration = PathConfiguration(sources: [
        .server(URL(string: "https://your-server.com/configurations/ios_v1.json")!)
    ])

    private lazy var session: Session = {
        let session = Session(webView: TurboConfig.shared.makeWebView())
        session.delegate = self
        session.pathConfiguration = pathConfiguration
        return session
    }()

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options: UIScene.ConnectionOptions) {
        guard let windowScene = scene as? UIWindowScene else { return }

        window = UIWindow(windowScene: windowScene)
        window?.rootViewController = navigationController
        window?.makeKeyAndVisible()

        visit(url: URL(string: "https://your-server.com/")!)
    }

    private func visit(url: URL) {
        let viewController = VisitableViewController(url: url)
        navigationController.pushViewController(viewController, animated: true)
        session.visit(viewController)
    }
}

extension SceneDelegate: SessionDelegate {
    func session(_ session: Session, didProposeVisit proposal: VisitProposal) {
        let viewController = VisitableViewController(url: proposal.url)

        if proposal.options.action == .replace {
            navigationController.setViewControllers([viewController], animated: false)
        } else {
            navigationController.pushViewController(viewController, animated: true)
        }

        session.visit(viewController)
    }

    func session(_ session: Session, didFailRequestForVisitable visitable: Visitable, error: Error) {
        // Handle errors
        print("Request failed: \(error)")
    }

    func sessionWebViewProcessDidTerminate(_ session: Session) {
        session.reload()
    }
}
```

### 4. TurboConfig.swift (WebView Configuration)

```swift
import UIKit
import WebKit
import Turbo

class TurboConfig {
    static let shared = TurboConfig()

    func makeWebView() -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.applicationNameForUserAgent = "Turbo Native iOS"

        // Enable ActionCable WebSocket connections
        configuration.websiteDataStore = .default()

        let webView = WKWebView(frame: .zero, configuration: configuration)

        // Enable native bridge
        Bridge.initialize(webView)

        return webView
    }
}
```

### 5. Native Bridge Handler

```swift
import WebKit
import Turbo

class NativeBridgeHandler: NSObject, WKScriptMessageHandler {
    func userContentController(_ userContentController: WKUserContentController,
                                didReceive message: WKScriptMessage) {
        guard let body = message.body as? String,
              let data = body.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let action = json["action"] as? String else { return }

        switch action {
        case "hapticFeedback":
            handleHaptic(json["data"] as? [String: Any])
        case "showAlert":
            handleAlert(json["data"] as? [String: Any])
        case "share":
            handleShare(json["data"] as? [String: Any])
        default:
            break
        }
    }

    private func handleHaptic(_ data: [String: Any]?) {
        let type = data?["type"] as? String ?? "light"

        switch type {
        case "success":
            UINotificationFeedbackGenerator().notificationOccurred(.success)
        case "warning":
            UINotificationFeedbackGenerator().notificationOccurred(.warning)
        case "error":
            UINotificationFeedbackGenerator().notificationOccurred(.error)
        case "heavy":
            UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
        case "medium":
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        default:
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        }
    }

    private func handleAlert(_ data: [String: Any]?) {
        // Implement native alert
    }

    private func handleShare(_ data: [String: Any]?) {
        // Implement share sheet
    }
}
```

## Android Setup (Turbo Android)

### 1. Add Dependencies (build.gradle)

```gradle
dependencies {
    implementation 'dev.hotwire:turbo:7.1.0'
}
```

### 2. MainActivity.kt

```kotlin
package com.example.metacognitivechat

import android.os.Bundle
import dev.hotwire.turbo.activities.TurboActivity
import dev.hotwire.turbo.delegates.TurboActivityDelegate

class MainActivity : TurboActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)

        val startLocation = "https://your-server.com/"
        val pathConfigurationLocation = "https://your-server.com/configurations/android_v1.json"

        delegate.registerPathConfiguration(pathConfigurationLocation)
        delegate.visit(startLocation)
    }
}
```

## Development Tips

### Local Development

For local testing, use ngrok or similar:

```bash
ngrok http 3000
```

Then update your app to use the ngrok URL.

### ActionCable WebSocket

Ensure your production ActionCable config allows WebSocket connections:

```ruby
# config/environments/production.rb
config.action_cable.allowed_request_origins = [
  'https://your-server.com',
  /http:\/\/localhost:\d+/  # For development
]
```

### Debug Mode

Add debug logging in development:

```javascript
// In chat_controller.js
if (process.env.NODE_ENV === 'development') {
  console.log('Native bridge available:', NativeBridge.isNativeApp())
}
```

## Checklist

- [ ] Create iOS Xcode project
- [ ] Add Turbo iOS package
- [ ] Configure SceneDelegate
- [ ] Implement native bridge handlers
- [ ] Create Android project
- [ ] Add Turbo Android dependency
- [ ] Configure MainActivity
- [ ] Test ActionCable streaming
- [ ] Test haptic feedback
- [ ] Test modal presentation
- [ ] Configure push notifications (optional)
