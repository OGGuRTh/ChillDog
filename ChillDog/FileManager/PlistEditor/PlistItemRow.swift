import SwiftUI
import UIKit

// Tree row for the plist editor. Ported from Swiss Knife's ItemRow and
// restyled for the ChillDog dark glass look.

struct PlistItemRow: View {
    @EnvironmentObject private var pmgr: PlistEditorManager
    @Binding var item: PlistItem
    let hierarchy: Int

    var body: some View {
        Group {
            if item.type == .dict || item.type == .array || item.type == .data {
                HStack {
                    Button {
                        item.isExpanded.toggle()
                    } label: {
                        HStack {
                            Image(systemName: "chevron.down")
                                .font(.body.weight(.semibold))
                                .imageScale(.small)
                                .rotationEffect(.degrees(item.isExpanded ? 0 : -90))
                                .animation(.easeInOut(duration: 0.2), value: item.isExpanded)
                            Text(item.key)
                                .foregroundStyle(.white)
                                .lineLimit(1)
                        }
                    }
                    .buttonStyle(.plain)
                    Spacer()
                    if item.type != .data {
                        Text("\(item.type.label) (\(item.dictVal.count.description))")
                            .foregroundStyle(.white.opacity(0.5))
                    } else {
                        Text(item.type.label)
                            .foregroundStyle(.white.opacity(0.5))
                    }
                    NavigationLink {
                        PlistItemEditorSheet(item: $item)
                            .environmentObject(pmgr)
                    } label: {
                        Image(systemName: "info.circle")
                            .foregroundStyle(.white.opacity(0.4))
                    }
                }
                .listRowBackground(rowBackground)

                if item.isExpanded {
                    if item.type == .data {
                        Text(item.stringVal)
                            .font(.system(size: 12, design: .monospaced))
                            .foregroundStyle(.white.opacity(0.75))
                            .lineLimit(12)
                            .listRowBackground(rowBackground)
                    } else {
                        ForEach($item.dictVal) { $child in
                            PlistItemRow(item: $child, hierarchy: hierarchy + 1)
                                .environmentObject(pmgr)
                        }
                    }
                }
            } else {
                NavigationLink {
                    PlistItemEditorSheet(item: $item)
                        .environmentObject(pmgr)
                } label: {
                    HStack {
                        Text(item.key)
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        Spacer()
                        Text(item.stringVal)
                            .lineLimit(1)
                            .foregroundStyle(.white.opacity(0.55))
                    }
                }
                .listRowBackground(rowBackground)
            }
        }
        .contextMenu {
            Menu {
                Button("Копировать ключ") {
                    UIPasteboard.general.string = item.key
                }
                Button("Копировать значение") {
                    UIPasteboard.general.string = item.stringVal
                }
            } label: {
                Label("Копировать…", systemImage: "doc.on.doc")
            }
        }
    }

    private var rowBackground: some View {
        Color.black.opacity(0.16 + min(0.14, Double(hierarchy) * 0.05))
    }
}
