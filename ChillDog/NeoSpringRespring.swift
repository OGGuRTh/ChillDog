import Combine
import SwiftUI
import UIKit
import WebKit

// Respring mechanism — 1:1 port of Swiss Knife's Core/System/Respring.swift
// (which is the WebKit approach developed by @neonmodder123, Swift port by
// @skadz108, and used by Erosion). The key difference from the earlier build:
// the payload is loaded into a SEPARATE UIWindow with a window level above the
// status bar, exactly like upstream, instead of a SwiftUI cover. This matches
// the mechanism that actually works on device.

private enum CDRespringConstants {
    static let payloadHTML = """
    <!DOCTYPE html>
    <html>
        <head>
            <meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no">
            <style>
                * { margin: 0; padding: 0; }
                body, html { width: 100%; height: 100%; overflow: hidden; background: transparent; }
            </style>
        </head>
        <body>
            <iframe id="frame" style="width:100%; height:100%; border:none;" srcdoc="" sandbox="allow-forms allow-modals allow-orientation-lock allow-pointer-lock allow-popups allow-presentation allow-scripts"></iframe>
            <script>
                const frame = document.getElementById('frame');
                const script = `
                    <html>
                    <body>
                        <script>
                            const container = document.createElement('div');
                            container.style.cssText = 'perspective: 1px; perspective-origin: 9999999% 9999999%;';
                            document.body.appendChild(container);

                            for (let i = 0; i < 600; i++) {
                                let d = document.createElement('div');
                                d.style.cssText = 'position: absolute; width: 100vw; height: 100vh; backdrop-filter: blur(100px); -webkit-backdrop-filter: blur(100px); transform: translate3d(100000px, 100000px, ' + i + 'px) rotateY(90deg);';
                                container.appendChild(d);
                            }

                            setInterval(() => {
                                try {
                                    navigator.share({ title: 'R', text: 'R'.repeat(100000) }).catch(() => {});
                                } catch(e) {}
                                let x = new Uint8Array(1024 * 1024 * 16);
                                crypto.getRandomValues(x);
                            }, 0);
                        <\\/script>
                    </body>
                    </html>
                `;

                frame.srcdoc = script;
            </script>
        </body>
    </html>
    """
}

/// Loads the WebKit memory-pressure payload into a dedicated UIWindow raised
/// above the status bar. Mirrors Swiss Knife's �RespringService.
@MainActor
final class CDRespringService {
    static let shared = CDRespringService()

    private var triggerWindow: UIWindow?
    private var webView: WKWebView?

    private init() {}

    func trigger() {
        guard let windowScene = UIApplication.shared.connectedScenes
            .compactMap({ $0 as? UIWindowScene })
            .first(where: { $0.activationState == .foregroundActive }) ??
            UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first else {
            return
        }

        let config = WKWebViewConfiguration()
        let preferences = WKWebpagePreferences()
        preferences.allowsContentJavaScript = true
        config.defaultWebpagePreferences = preferences
        config.allowsInlineMediaPlayback = true

        let screenSize = windowScene.screen.bounds.size
        let hostWindow = UIWindow(windowScene: windowScene)
        hostWindow.frame = CGRect(origin: .zero, size: screenSize)
        hostWindow.windowLevel = UIWindow.Level(UIWindow.Level.statusBar.rawValue + 100)
        hostWindow.backgroundColor = .clear
        hostWindow.isHidden = false

        let webView = WKWebView(frame: hostWindow.bounds, configuration: config)
        webView.isOpaque = false
        webView.backgroundColor = .clear
        webView.scrollView.isScrollEnabled = false

        let rootVC = UIViewController()
        rootVC.view.backgroundColor = .clear
        rootVC.view.addSubview(webView)
        hostWindow.rootViewController = rootVC

        self.webView = webView
        self.triggerWindow = hostWindow

        webView.loadHTMLString(CDRespringConstants.payloadHTML, baseURL: nil)
    }
}

/// SwiftUI view hosting the upstream payload. Used directly (without the
/// separate-window service) when a simpler in-tree presentation is preferred.
struct CDNeoSpringRespringView: UIViewRepresentable {
    final class Coordinator {
        var didLoad = false
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        let preferences = WKWebpagePreferences()
        preferences.allowsContentJavaScript = true
        config.defaultWebpagePreferences = preferences
        config.allowsInlineMediaPlayback = true

        let webView = WKWebView(frame: UIScreen.main.bounds, configuration: config)
        webView.isOpaque = false
        webView.backgroundColor = .clear
        webView.scrollView.isScrollEnabled = false
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        guard !context.coordinator.didLoad else { return }
        context.coordinator.didLoad = true
        webView.loadHTMLString(CDRespringConstants.payloadHTML, baseURL: nil)
    }
}

/// Full-screen respring flow. Presented as a `fullScreenCover` directly from
/// the menu button (never from inside an alert — presenting a cover right after
/// dismissing an alert is dropped by UIKit, which is why the earlier build
/// appeared to "do nothing"). The actual payload fires through the dedicated
/// window service exactly like Swiss Knife.
struct NeoSpringFlow: View {
    @Environment(\.dismiss) private var dismiss

    enum Phase {
        case confirm
        case arming
        case firing
    }

    @State private var phase: Phase = .confirm
    @State private var didResign = false

    var body: some View {
        ZStack {
            // Full black base: familiar black flash + clean compositor surface.
            Color.black.ignoresSafeArea()

            switch phase {
            case .confirm:
                confirmationPanel
            case .arming:
                confirmationPanel
                    .opacity(0.6)
                ProgressView()
                    .tint(.white)
                    .scaleEffect(1.4)
            case .firing:
                // The dedicated window carries the payload (windowLevel above
                // the status bar). The cover shows the black flash + abort.
                CDNeoSpringRespringView()
                    .ignoresSafeArea()
                    .allowsHitTesting(false)

                VStack {
                    Spacer()
                    Button {
                        dismiss()
                    } label: {
                        Text("Скрыть, если SpringBoard не перезапускается")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(.white.opacity(0.45))
                            .padding(.horizontal, 16)
                            .padding(.vertical, 10)
                    }
                    .buttonStyle(.plain)
                    .padding(.bottom, 28)
                }
            }
        }
        .preferredColorScheme(.dark)
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.willResignActiveNotification)) { _ in
            // SpringBoard is restarting and the app is leaving the foreground.
            didResign = true
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in
            if didResign { dismiss() }
        }
        .task {
            // Safety: if the payload is blocked on this iOS build, dismiss on
            // its own instead of leaving a permanent black screen.
            try? await Task.sleep(nanoseconds: 30_000_000_000)
            if phase == .firing { dismiss() }
        }
    }

    private var confirmationPanel: some View {
        VStack(spacing: 26) {
            Spacer()

            Image(systemName: "arrow.counterclockwise.circle.fill")
                .font(.system(size: 44, weight: .regular))
                .foregroundStyle(Color.red.opacity(0.9))

            VStack(spacing: 10) {
                Text("Respring")
                    .font(.system(size: 26, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                Text("NeoSpring перезапустит интерфейс SpringBoard через WebKit.\nНа несколько секунд экран станет чёрным, приложение уйдёт в фон.\nНесохранённые данные других приложений могут быть потеряны.")
                    .font(.system(size: 13))
                    .foregroundStyle(.white.opacity(0.66))
                    .multilineTextAlignment(.center)
                    .lineSpacing(4)
            }

            VStack(spacing: 12) {
                Button(action: fire) {
                    Text("Respring")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 15)
                        .background(Color.red, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .buttonStyle(.plain)

                Button {
                    dismiss()
                } label: {
                    Text("Отмена")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(.white.opacity(0.85))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                }
                .buttonStyle(.plain)
            }

            Spacer()
        }
        .padding(.horizontal, 40)
        .frame(maxWidth: .infinity)
        .background(
            LinearGradient(
                colors: [Color(red: 0.10, green: 0.11, blue: 0.16), Color.black],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()
        )
    }

    private func fire() {
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        phase = .arming
        // Let the confirm panel settle before the payload takes the screen;
        // also gives SpringBoard's render server a clean frame.
        Task {
            try? await Task.sleep(nanoseconds: 450_000_000)
            phase = .firing
            // Fire the payload through the dedicated window (Swiss Knife flow).
            await CDRespringService.shared.trigger()
        }
    }
}

/// Shared trigger for the NeoSpring flow. The home screen presents a
/// `fullScreenCover` bound to `isPresented`, so any tweak screen can ask for a
/// respring after Apply without owning the cover itself.
final class RespringController: ObservableObject {
    static let shared = RespringController()

    @Published var isPresented = false

    private init() {}

    func request() {
        DispatchQueue.main.async { [weak self] in
            self?.isPresented = true
        }
    }
}
