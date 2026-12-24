import SwiftUI

// Single plist item editor sheet. Ported from Swiss Knife's ModifyItemPage
// and adapted to the ChillDog helpers.

struct PlistItemEditorSheet: View {
    @EnvironmentObject private var pmgr: PlistEditorManager
    @Environment(\.dismiss) var dismiss

    @State var ogItem: PlistItem = PlistItem(key: "", value: "")
    @Binding var item: PlistItem
    @State private var isEditing = false
    @State private var alert: CDAlert?

    var body: some View {
        ZStack {
            BackgroundView()
            List {
                Section {
                    if isEditing {
                        TextField("Key", text: $item.key)
                            .foregroundStyle(.white)
                    } else {
                        Text(item.key).foregroundStyle(.white)
                    }
                    Picker("Type", selection: $item.type) {
                        ForEach(PlistItemType.allCases, id: \.self) { type in
                            if type != .unknown {
                                Text(type.label).identityTag(type)
                            }
                        }
                    }
                    .disabled(!isEditing)
                } header: {
                    CDHeaderLabel("Параметры", symbol: "creditcard")
                }

                Section {
                    switch item.type {
                    case .dict, .array:
                        Button("Добавить элемент") {
                            item.dictVal.insert(PlistItem(key: "New Item", value: ""), at: 0)
                        }
                        .disabled(!isEditing)
                        ForEach($item.dictVal) { $nestItem in
                            PlistItemRow(item: $nestItem, hierarchy: 0)
                                .environmentObject(pmgr)
                                .disabled(isEditing && nestItem.key == "New Item")
                                .swipeActions {
                                    if isEditing {
                                        Button(role: .destructive) {
                                            item.dictVal.removeAll { $0.id == nestItem.id }
                                        } label: {
                                            Image(systemName: "trash")
                                        }
                                    }
                                }
                        }
                    case .data:
                        Text(item.stringVal)
                            .font(.system(size: 12, design: .monospaced))
                            .foregroundStyle(.white.opacity(0.8))
                    case .bool:
                        Toggle(item.boolVal.description.capitalized, isOn: $item.boolVal)
                            .tint(.mint)
                            .disabled(!isEditing)
                    default:
                        TextField(item.type.label, text: $item.stringVal)
                            .foregroundStyle(.white)
                            .disabled(!isEditing)
                    }
                } header: {
                    if item.type == .dict || item.type == .array {
                        CDHeaderLabel("Значение (\(item.dictVal.count))", symbol: "character.cursor.ibeam")
                    } else {
                        CDHeaderLabel("Значение", symbol: "character.cursor.ibeam")
                    }
                }

                if isEditing {
                    Button("Удалить элемент", role: .destructive) {
                        let res = pmgr.writePlistItems(delItem: item)
                        if !res {
                            alert = CDAlert(title: "Не удалось удалить элемент", message: "Проверьте права доступа к файлу.")
                        } else {
                            CDHaptics.soft()
                            dismiss()
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
        }
        .navigationTitle("\(item.key)")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(isEditing)
        .onAppear {
            let plistItem = pmgr.plistArray.first(where: { $0.id == item.id }) ?? item
            ogItem = plistItem
        }
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                if isEditing {
                    Button {
                        item = ogItem
                        isEditing = false
                    } label: {
                        Text("Отмена")
                    }
                }
            }
            ToolbarItem(placement: .navigationBarTrailing) {
                if isEditing {
                    Button {
                        let res = pmgr.writePlistItems(newItem: item)
                        if res {
                            CDHaptics.soft()
                        } else {
                            alert = CDAlert(title: "Не удалось сохранить", message: "Проверьте права доступа к файлу.")
                            item = ogItem
                        }
                        isEditing = false
                    } label: {
                        Text("Сохранить").font(.system(size: 15, weight: .semibold))
                    }
                } else {
                    if pmgr.isWritable {
                        Button {
                            isEditing = true
                        } label: {
                            Image(systemName: "pencil")
                        }
                    }
                }
            }
        }
        .cdAlert($alert)
    }
}

// Small identity tag helper to keep the ForEach picker syntax clean.
private extension Text {
    func identityTag<ID: Hashable>(_ id: ID) -> some View {
        self.tag(id)
    }
}
