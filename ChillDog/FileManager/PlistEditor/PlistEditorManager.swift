import Combine
import Foundation

// Plist editor manager + model. Ported from Swiss Knife's PlistManager
// (Filos/Digger lineage) and adapted to read/write through Hotd0gEngine so
// files in the hotd0g sandbox volume can be browsed and edited in place.

// MARK: - Model

struct PlistItem: Identifiable {
    var id = UUID()
    var key: String
    var rawVal: Any?
    var type: PlistItemType = .unknown
    var index: Int?
    var isExpanded: Bool

    var stringVal: String = ""
    var boolVal: Bool = false
    var dictVal: [PlistItem] = []

    init(key: String, value: Any, isExpanded: Bool = false) {
        self.key = key
        self.rawVal = value
        self.isExpanded = isExpanded
        self.type = PlistItemType.of(value)

        switch rawVal {
        case let v as String: stringVal = v
        case let v as Int: stringVal = String(v)
        case let v as Double: stringVal = String(v)
        case let v as Bool: boolVal = v
        case let v as Data: stringVal = v.base64EncodedString()
        case let v as [String: Any]:
            dictVal = v.map { PlistItem(key: $0.key, value: $0.value) }
                .sorted { $0.key < $1.key }
            stringVal = v.description
        case let v as [Any]:
            dictVal = v.enumerated().map { index, value in
                var newItem = PlistItem(key: "Item \(index)", value: value)
                newItem.index = index
                return newItem
            }
            stringVal = v.description
        default:
            break
        }
    }

    func getRawValue() -> Any {
        switch type {
        case .string: return stringVal
        case .int: return Int(stringVal) ?? 0
        case .double: return Double(stringVal) ?? 0
        case .bool: return boolVal
        case .data:
            if let data = rawVal as? Data { return data }
            if let data = Data(base64Encoded: stringVal) { return data }
            return Data(stringVal.utf8)
        case .dict:
            var rawDict = [String: Any]()
            for item in dictVal {
                rawDict[item.key] = item.getRawValue()
            }
            return rawDict
        case .array:
            var rawArray = [Any]()
            for item in dictVal {
                rawArray.append(item.getRawValue())
            }
            return rawArray
        case .unknown: return rawVal ?? ""
        }
    }
}

enum PlistItemType: String, CaseIterable, Hashable {
    case string, int, double, bool, data, dict, array, unknown

    var label: String {
        switch self {
        case .string: return "String"
        case .int: return "Integer"
        case .double: return "Double"
        case .bool: return "Boolean"
        case .data: return "Data"
        case .dict: return "Dictionary"
        case .array: return "Array"
        default: return "Unknown"
        }
    }

    static func of(_ value: Any?) -> PlistItemType {
        switch value {
        case is String: return .string
        case is Int: return .int
        case is Double: return .double
        case is Bool: return .bool
        case is Data: return .data
        case is [String: Any]: return .dict
        case is [Any]: return .array
        default: return .unknown
        }
    }
}

// MARK: - Manager

final class PlistEditorManager: ObservableObject {
    @Published var plistArray: [PlistItem] = []
    @Published var path: String = ""
    @Published var isWritable = false
    @Published var format: PropertyListSerialization.PropertyListFormat = .binary
    @Published var fileName: String = ""

    func loadPlistItems(from path: String) -> Bool {
        self.path = path
        fileName = (path as NSString).lastPathComponent
        isWritable = false
        plistArray = [PlistItem(key: "Root", value: [], isExpanded: true)]

        guard let data = try? Hotd0gEngine.shared.readFile(at: path, maxBytes: 32 * 1_048_576) else {
            return false
        }

        var detected: PropertyListSerialization.PropertyListFormat = .binary
        guard let object = try? PropertyListSerialization.propertyList(from: data, options: [], format: &detected) else {
            return false
        }
        format = detected

        if let rawDict = object as? [String: Any] {
            for key in rawDict.keys {
                if let value = rawDict[key] {
                    plistArray[0].dictVal.append(PlistItem(key: key, value: value))
                }
            }
        } else if let rawArray = object as? [Any] {
            for (index, value) in rawArray.enumerated() {
                var item = PlistItem(key: "Item \(index)", value: value)
                item.index = index
                plistArray[0].dictVal.append(item)
            }
        } else {
            return false
        }

        plistArray[0].dictVal.sort { $0.key < $1.key }
        return true
    }

    @discardableResult
    func writePlistItems(newItem: PlistItem? = nil, delItem: PlistItem? = nil) -> Bool {
        if let newItem {
            if !replacePlistItem(items: &plistArray, newItem: newItem) {
                return false
            }
        }
        if let delItem {
            if !deletePlistItem(items: &plistArray, target: delItem) {
                return false
            }
        }

        var dictToWrite: [String: Any] = [:]
        for item in plistArray[0].dictVal {
            dictToWrite[item.key] = item.getRawValue()
        }

        do {
            let data = try PropertyListSerialization.data(fromPropertyList: dictToWrite, format: format, options: 0)
            try Hotd0gEngine.shared.writeFile(at: path, data: data)
            return true
        } catch {
            return false
        }
    }

    @discardableResult
    func addRootItem(key: String, value: Any = "") -> Bool {
        let trimmed = key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }
        guard !plistArray[0].dictVal.contains(where: { $0.key == trimmed }) else { return false }
        plistArray[0].dictVal.append(PlistItem(key: trimmed, value: value))
        plistArray[0].dictVal.sort { $0.key < $1.key }
        return writePlistItems()
    }

    @discardableResult
    func setFormat(_ newFormat: PropertyListSerialization.PropertyListFormat) -> Bool {
        format = newFormat
        return writePlistItems()
    }

    func exportedData(as output: PropertyListSerialization.PropertyListFormat) -> Data? {
        var dictToWrite: [String: Any] = [:]
        for item in plistArray[0].dictVal {
            dictToWrite[item.key] = item.getRawValue()
        }
        return try? PropertyListSerialization.data(fromPropertyList: dictToWrite, format: output, options: 0)
    }

    // MARK: Recursive helpers

    func replacePlistItem(items: inout [PlistItem], newItem: PlistItem) -> Bool {
        for item in items.indices {
            if items[item].id == newItem.id {
                items[item] = newItem
                return true
            }
            if replacePlistItem(items: &items[item].dictVal, newItem: newItem) {
                return true
            }
        }
        return false
    }

    func deletePlistItem(items: inout [PlistItem], target: PlistItem) -> Bool {
        for item in items.indices {
            if items[item].id == target.id {
                items.removeAll { $0.id == target.id }
                return true
            }
            if deletePlistItem(items: &items[item].dictVal, target: target) {
                return true
            }
        }
        return false
    }
}
