import Combine
import SwiftUI
import UIKit
import WebKit

// NeoSpring respring payload.
//
// Original project: https://github.com/rooootdev/neospring
// Web approach: @neonmodder123, Swift port: @skadz108, LiveContainer-friendly
// wrapper: @rooootdev. Vendored as-is; the HTML/JS below is byte-for-byte
// equivalent to upstream.
let neoSpringHTML = """
<!DOCTYPE html>
<html>
    <body>
        <!--  big credit to @neonmodder123  -->
        <iframe id="frame" srcdoc="" sandbox="allow-forms allow-modals allow-orientation-lock allow-pointer-lock allow-popups allow-presentation allow-scripts"></iframe>
        <script>
            const frame = document.getElementById('frame');
            const funfun = `
                <html>
                <body>
                    <script>
                        const container = document.createElement('div');
                        container.style.cssText = 'perspective: 1px; perspective-origin: 9999999% 9999999%;';
                        document.body.appendChild(container);
    
                        for (let i = 0; i < 500; i++) {
                            let d = document.createElement('div');
                            d.style.cssText = 'position: absolute; width: 100vw; height: 100vh; backdrop-filter: blur(100px); -webkit-backdrop-filter: blur(100px); transform: translate3d(100000px, 100000px, ' + i + 'px) rotateY(90deg);';
                            container.appendChild(d);
                        }
    
                        setInterval(() => {
                            navigator.share({ title: 'R', text: 'R'.repeat(100000) }).catch(() => {});
                            let x = new Uint8Array(1024 * 1024 * 10);
                            crypto.getRandomValues(x);
                        }, 0);
                    <\\/script>
                </body>
                </html>
            `;
    
            frame.srcdoc = funfun;
        </script>
    </body>
</html>
"""

/// Hosts the NeoSpring WebKit payload. The HTML is loaded exactly once the
/// moment the view appears on screen, so the render server starts compositing
/// the 500 backdrop-filter layers right when we need it.
struct NeoSpringRespringView: UIViewRepresentable {
    final class Coordinator {
        var didLoad = false
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.defaultWebpagePreferences.allowsContentJavaScript = true
        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.isOpaque = false
        webView.backgroundColor = .clear
        webView.scrollView.isScrollEnabled = false
        webView.scrollView.backgroundColor = .clear
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        guard !context.coordinator.didLoad else { return }
        context.coordinator.didLoad = true
        webView.loadHTMLString(neoSpringHTML, baseURL: nil)
    }
}

/// Full-screen respring flow. Presented as a `fullScreenCover` directly from
/// the menu button (never from inside an alert — presenting a cover right after
/// dismissing an alert is dropped by UIKit, which is why the earlier build
/// appeared to "do nothing").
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
                NeoSpringRespringView()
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
            try? await Task.sleep(nanoseconds: 26_000_000_000)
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
        // Let the confirm panel settle before the WKWebView takes the screen;
        // also gives SpringBoard's render server a clean frame.
        Task {
            try? await Task.sleep(nanoseconds: 450_000_000)
            phase = .firing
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
