#if os(macOS)
import SwiftUI
import AppKit

enum WindowChromePhase: Equatable {
    case immersive
    case standard
}

struct WindowAccessor: NSViewRepresentable {
    var phase: WindowChromePhase
    private let immersiveCornerRadius: CGFloat = 26
    var minimumWindowSize = NSSize(width: 860, height: 620)

    func makeCoordinator() -> Coordinator {
        Coordinator(latestPhase: phase, latestMinimumWindowSize: minimumWindowSize)
    }

    func makeNSView(context: Context) -> NSView {
        context.coordinator.latestPhase = phase
        context.coordinator.latestMinimumWindowSize = minimumWindowSize

        let view = TrackingWindowView()
        view.wantsLayer = true
        view.layer?.backgroundColor = NSColor.clear.cgColor
        view.onWindowAvailable = { window in
            apply(
                phase: context.coordinator.latestPhase,
                to: window,
                coordinator: context.coordinator,
                animated: false
            )
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        context.coordinator.latestPhase = phase
        context.coordinator.latestMinimumWindowSize = minimumWindowSize
        DispatchQueue.main.async {
            guard let window = nsView.window else { return }
            apply(
                phase: context.coordinator.latestPhase,
                to: window,
                coordinator: context.coordinator,
                animated: true
            )
        }
    }

    @MainActor
    private func apply(
        phase: WindowChromePhase,
        to window: NSWindow,
        coordinator: Coordinator,
        animated: Bool
    ) {
        let isInitialConfiguration = coordinator.configuredWindow !== window
        let phaseChanged = coordinator.lastAppliedPhase != phase
        let minimumWindowSizeChanged = coordinator.lastAppliedMinimumWindowSize != minimumWindowSize

        guard isInitialConfiguration || phaseChanged || minimumWindowSizeChanged else {
            return
        }

        window.minSize = minimumWindowSize
        window.contentMinSize = minimumWindowSize
        window.isReleasedWhenClosed = false
        window.collectionBehavior = [.fullScreenPrimary]

        let desiredStyleMask: NSWindow.StyleMask = [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView]
        if window.styleMask != desiredStyleMask {
            window.styleMask = desiredStyleMask
        }

        switch phase {
        case .immersive:
            window.isMovableByWindowBackground = true
            window.backgroundColor = .clear
            window.isOpaque = false
            window.hasShadow = false
            setSuperviewBackgroundColor(.clear, for: window)
            applyCornerMask(to: window, radius: immersiveCornerRadius, masksToBounds: true, phase: phase)
            if phaseChanged {
                updateButtonVisibility(for: window, hidden: true, animated: animated)
            }

        case .standard:
            window.isMovableByWindowBackground = true
            window.backgroundColor = .clear
            window.isOpaque = false
            window.hasShadow = true
            setSuperviewBackgroundColor(.clear, for: window)
            applyCornerMask(to: window, radius: 0, masksToBounds: false, phase: phase)
            if phaseChanged {
                updateButtonVisibility(for: window, hidden: false, animated: animated)
            }
        }

        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.toolbar = nil
        if #available(macOS 11.0, *) {
            window.titlebarSeparatorStyle = .none
        }

        clearWindowBackgroundHierarchy(for: window)
        if isInitialConfiguration {
            DispatchQueue.main.async {
                window.titlebarAppearsTransparent = true
                clearWindowBackgroundHierarchy(for: window)
                setSuperviewBackgroundColor(.clear, for: window)
            }
        }

        if phaseChanged || minimumWindowSizeChanged {
            updateWindowSize(for: window, animated: animated && phaseChanged)
        }

        window.alphaValue = 1
        window.invalidateShadow()

        coordinator.configuredWindow = window
        coordinator.lastAppliedPhase = phase
        coordinator.lastAppliedMinimumWindowSize = minimumWindowSize
    }

    private func setSuperviewBackgroundColor(_ color: NSColor, for window: NSWindow) {
        window.contentView?.wantsLayer = true
        window.contentView?.layer?.backgroundColor = color.cgColor
        if let superview = window.contentView?.superview {
            superview.wantsLayer = true
            superview.layer?.backgroundColor = color.cgColor
        }
    }

    private func applyCornerMask(to window: NSWindow, radius: CGFloat, masksToBounds: Bool, phase: WindowChromePhase) {
        window.contentView?.wantsLayer = true
        window.contentView?.layer?.cornerRadius = 0
        window.contentView?.layer?.masksToBounds = false

        if let superview = window.contentView?.superview {
            superview.wantsLayer = true
            superview.layer?.cornerRadius = 0
            superview.layer?.masksToBounds = false
            superview.layer?.mask = nil
        }
    }

    private func updateButtonVisibility(for window: NSWindow, hidden: Bool, animated: Bool) {
        let buttons = [
            window.standardWindowButton(.closeButton),
            window.standardWindowButton(.miniaturizeButton),
            window.standardWindowButton(.zoomButton)
        ]

        positionTrafficLightButtons(for: window)

        for button in buttons {
            guard let button else { continue }
            button.isHidden = false
            if animated {
                NSAnimationContext.runAnimationGroup { context in
                    context.duration = 0.24
                    button.animator().alphaValue = hidden ? 0 : 1
                } completionHandler: {
                    button.isHidden = hidden
                }
            } else {
                button.alphaValue = hidden ? 0 : 1
                button.isHidden = hidden
            }
        }
    }

    private func positionTrafficLightButtons(for window: NSWindow) {
        let buttons = [
            window.standardWindowButton(.closeButton),
            window.standardWindowButton(.miniaturizeButton),
            window.standardWindowButton(.zoomButton)
        ].compactMap { $0 }

        guard !buttons.isEmpty else { return }

        let leadingInset: CGFloat = 14
        let topInset: CGFloat = 10
        let horizontalSpacing: CGFloat = 8
        var nextX = leadingInset

        for button in buttons {
            var frame = button.frame
            frame.origin.x = nextX
            frame.origin.y = topInset
            button.setFrameOrigin(frame.origin)
            nextX += frame.width + horizontalSpacing
        }
    }

    private func clearWindowBackgroundHierarchy(for window: NSWindow) {
        var viewsToClear: [NSView] = []

        if let frameRoot = window.contentView?.superview {
            viewsToClear.append(frameRoot)
            collectAncestorChain(from: frameRoot, into: &viewsToClear)
            collectTitlebarSubviewTree(from: frameRoot, contentView: window.contentView, into: &viewsToClear)
        }

        for view in viewsToClear {
            if view === window.contentView || view is NSVisualEffectView {
                continue
            }
            view.wantsLayer = true
            view.layer?.backgroundColor = NSColor.clear.cgColor
            view.layer?.isOpaque = false

            let className = String(describing: type(of: view))
            if className == "NSTitlebarBackgroundView" {
                view.isHidden = true
                view.alphaValue = 0
            }
        }
    }

    private func updateWindowSize(for window: NSWindow, animated: Bool) {
        let targetFrame = window.frameRect(forContentRect: NSRect(origin: .zero, size: minimumWindowSize))
        var nextFrame = window.frame

        if animated {
            let currentCenter = NSPoint(x: nextFrame.midX, y: nextFrame.midY)
            nextFrame.size = targetFrame.size
            nextFrame.origin.x = currentCenter.x - (targetFrame.width / 2)
            nextFrame.origin.y = currentCenter.y - (targetFrame.height / 2)

            if let screenRect = (window.screen ?? NSScreen.main)?.visibleFrame {
                nextFrame.origin.x = min(max(nextFrame.origin.x, screenRect.minX), max(screenRect.minX, screenRect.maxX - targetFrame.width))
                nextFrame.origin.y = min(max(nextFrame.origin.y, screenRect.minY), max(screenRect.minY, screenRect.maxY - targetFrame.height))
            }

            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.28
                context.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
                window.animator().setFrame(nextFrame, display: true)
            }
            return
        }

        if let screen = window.screen ?? NSScreen.main {
            let screenRect = screen.visibleFrame
            nextFrame.size = targetFrame.size
            nextFrame.origin.x = screenRect.minX + (screenRect.width - targetFrame.width) / 2
            nextFrame.origin.y = screenRect.minY + (screenRect.height - targetFrame.height) / 2
        } else {
            nextFrame.origin.y += nextFrame.height - targetFrame.height
            nextFrame.size = targetFrame.size
        }

        window.setFrame(nextFrame, display: true, animate: false)
    }

    private func collectAncestorChain(from view: NSView, into views: inout [NSView]) {
        var current = view.superview
        while let unwrappedCurrent = current {
            views.append(unwrappedCurrent)
            current = unwrappedCurrent.superview
        }
    }

    private func collectTitlebarSubviewTree(from view: NSView, contentView: NSView?, into views: inout [NSView]) {
        for subview in view.subviews {
            if subview === contentView || subview is NSVisualEffectView {
                continue
            }
            views.append(subview)
            collectTitlebarSubviewTree(from: subview, contentView: contentView, into: &views)
        }
    }

    final class Coordinator {
        weak var configuredWindow: NSWindow?
        var lastAppliedPhase: WindowChromePhase?
        var lastAppliedMinimumWindowSize: NSSize?
        var latestPhase: WindowChromePhase
        var latestMinimumWindowSize: NSSize

        init(latestPhase: WindowChromePhase, latestMinimumWindowSize: NSSize) {
            self.latestPhase = latestPhase
            self.latestMinimumWindowSize = latestMinimumWindowSize
        }
    }

    final class TrackingWindowView: NSView {
        var onWindowAvailable: ((NSWindow) -> Void)?

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            if let window {
                onWindowAvailable?(window)
            }
        }
    }
}
#else
import SwiftUI

enum WindowChromePhase: Equatable {
    case immersive
    case standard
}

struct WindowAccessor: View {
    var phase: WindowChromePhase
    var minimumWindowSize = CGSize(width: 860, height: 620)

    var body: some View {
        Color.clear
    }
}
#endif
