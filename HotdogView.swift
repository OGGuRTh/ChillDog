
import SwiftUI

struct HotdogView: View {
    @State private var logs: [String] = [
        "ChillDog hotd0g interface loaded.",
        "Native hotd0g engine is not linked.",
        "No privileged connection has been attempted."
    ]

    private let status = "Engine not linked"

    var body: some View {
        ZStack {
            BackgroundView()

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    VStack(alignment: .leading, spacing: 5) {
                        Text("hotd0g")
                            .font(.system(size: 32, weight: .bold))
                            .foregroundStyle(.white)

                        Text("System component")
                            .foregroundStyle(.white.opacity(0.55))
                    }

                    GlassPanel {
                        VStack(alignment: .leading, spacing: 12) {
                            Label("CONNECTION", systemImage: "cable.connector")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(.white.opacity(0.55))

                            HStack {
                                Circle()
                                    .fill(.orange)
                                    .frame(width: 9, height: 9)

                                Text(status)
                                    .foregroundStyle(.white)

                                Spacer()

                                Text("OFFLINE")
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundStyle(.orange)
                            }
                        }
                    }

                    GlassPanel {
                        VStack(alignment: .leading, spacing: 12) {
                            Label("COMPONENT STATUS",
                                  systemImage: "cpu")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(.white.opacity(0.55))

                            statusRow("Interface", value: "Loaded")
                            statusRow("Native engine", value: "Not linked")
                            statusRow("Connection", value: "Not tested")
                        }
                    }

                    GlassPanel {
                        VStack(alignment: .leading, spacing: 12) {
                            Label("CONSOLE",
                                  systemImage: "terminal")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(.white.opacity(0.55))

                            ForEach(Array(logs.enumerated()), id: \.offset) { _, line in
                                Text("> " + line)
                                    .font(.system(size: 12, design: .monospaced))
                                    .foregroundStyle(.white.opacity(0.8))
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                        }
                    }

                    Button {
                        logs.append("Check requested.")
                        logs.append("Cannot test: native engine is not linked.")
                    } label: {
                        Label("Check component", systemImage: "arrow.clockwise")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 15)
                            .background(.white.opacity(0.12))
                            .clipShape(RoundedRectangle(cornerRadius: 14))
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 22)
                .padding(.top, 24)
                .padding(.bottom, 35)
            }
        }
        .navigationBarTitleDisplayMode(.inline)
    }

    private func statusRow(_ title: String, value: String) -> some View {
        HStack {
            Text(title)
                .foregroundStyle(.white.opacity(0.7))
            Spacer()
            Text(value)
                .foregroundStyle(.white)
        }
        .font(.system(size: 14))
    }
}
