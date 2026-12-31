import Foundation

struct GatherItem: Codable, Identifiable, Equatable {
    var id = UUID()
    var text: String
    var createdAt = Date()
}

struct GatherList: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String
    var createdAt = Date()
    var items: [GatherItem] = []
}

struct CaptureReceipt: Codable, Equatable {
    let requestID: UUID
    let text: String
    let listName: String
    var confirmation: String { "Added ‘\(text)’ to \(listName)." }
}

struct GatherState: Codable {
    var schemaVersion = 1
    var lists: [GatherList] = []
    var receipts: [CaptureReceipt] = []
}

enum GatherError: Error, LocalizedError {
    case emptyName, duplicateName, emptyText, missingList, noMatch, badCommand, newerData
    var errorDescription: String? {
        switch self {
        case .emptyName: return "Give your list a name."
        case .duplicateName: return "A list with that name already exists. Choose a different name."
        case .emptyText: return "There’s no text to save."
        case .missingList: return "This list no longer exists."
        case .noMatch: return "Sorry, I couldn’t find the right list. Nothing was saved."
        case .badCommand: return "Nothing was saved. Say, for example: Add a tool library to my list Business Ideas."
        case .newerData: return "This data was saved by a newer version of array. Update the app to open it."
        }
    }
}

enum ListMatcher {
    static func normalized(_ value: String) -> String {
        value.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "en_US_POSIX"))
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }.joined(separator: " ")
    }
    static func uniqueKey(_ value: String) -> String {
        value.lowercased().split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
    }
    static func distance(_ lhs: String, _ rhs: String) -> Int {
        let a = Array(lhs), b = Array(rhs)
        var row = Array(0...b.count)
        for (i, x) in a.enumerated() {
            var next = [i + 1] + Array(repeating: 0, count: b.count)
            for (j, y) in b.enumerated() {
                next[j + 1] = min(next[j] + 1, row[j + 1] + 1, row[j] + (x == y ? 0 : 1))
            }
            row = next
        }
        return row[b.count]
    }
    static func match(_ spoken: String, in lists: [GatherList]) throws -> UUID {
        let key = normalized(spoken)
        guard !key.isEmpty else { throw GatherError.noMatch }
        let exact = lists.filter { normalized($0.name) == key }
        if exact.count == 1 { return exact[0].id }
        guard exact.isEmpty else { throw GatherError.noMatch }
        let ranked = lists.map { list -> (UUID, Double) in
            let candidate = normalized(list.name)
            let length = max(key.count, candidate.count)
            // Short names require exact matches; a one-letter difference can mean another list.
            let score = min(key.count, candidate.count) < 5 ? 0 : 1 - Double(distance(key, candidate)) / Double(max(1, length))
            return (list.id, score)
        }.sorted { $0.1 > $1.1 }
        guard let first = ranked.first, first.1 >= 0.82 else { throw GatherError.noMatch }
        if ranked.count > 1, first.1 - ranked[1].1 < 0.12 { throw GatherError.noMatch }
        return first.0
    }
}

struct CaptureCommand {
    let text: String
    let listName: String
    static func parse(_ input: String) throws -> CaptureCommand {
        // Greedy first group intentionally chooses the final explicit list delimiter.
        let pattern = #"(?is)^\s*(?:add\s+)?(.+)\s+(?:to|in)\s+(?:my\s+)?list\s+(.+?)\s*[.!?]?\s*$"#
        let regex = try NSRegularExpression(pattern: pattern)
        let range = NSRange(input.startIndex..., in: input)
        guard let match = regex.firstMatch(in: input, range: range),
              let textRange = Range(match.range(at: 1), in: input),
              let listRange = Range(match.range(at: 2), in: input) else { throw GatherError.badCommand }
        let text = String(input[textRange]).trimmingCharacters(in: .whitespacesAndNewlines)
        let list = String(input[listRange]).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !list.isEmpty else { throw GatherError.badCommand }
        return CaptureCommand(text: text, listName: list)
    }
}

/// A single authoritative iPhone store. Every operation reloads and commits under a
/// process-wide lock; UI, Siri, and Watch messages cannot overwrite stale snapshots.
final class GatherStore {
    static let shared = GatherStore(url: FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("Gather/lists.json"))
    private static let lock = NSRecursiveLock()
    let url: URL
    init(url: URL) { self.url = url }
    private func read() throws -> GatherState {
        guard FileManager.default.fileExists(atPath: url.path) else { return GatherState() }
        let state = try JSONDecoder().decode(GatherState.self, from: Data(contentsOf: url))
        guard state.schemaVersion == 1 else { throw GatherError.newerData }
        return state
    }
    func snapshot() throws -> GatherState {
        Self.lock.lock(); defer { Self.lock.unlock() }
        return try read()
    }
    private func transaction<T>(_ change: (inout GatherState) throws -> T) throws -> T {
        Self.lock.lock(); defer { Self.lock.unlock() }
        var state = try read()
        let result = try change(&state)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let data = try JSONEncoder().encode(state)
        #if os(iOS)
        try data.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        #else
        try data.write(to: url, options: .atomic)
        #endif
        NotificationCenter.default.post(name: .gatherChanged, object: nil)
        return result
    }
    @discardableResult func createList(_ name: String) throws -> UUID {
        try transaction { state in
            let value = try Self.validName(name, excluding: nil, state: state)
            let list = GatherList(name: value)
            state.lists.insert(list, at: 0)
            return list.id
        }
    }
    private static func validName(_ name: String, excluding id: UUID?, state: GatherState) throws -> String {
        let value = name.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
        guard !value.isEmpty else { throw GatherError.emptyName }
        guard !state.lists.contains(where: { $0.id != id && ListMatcher.uniqueKey($0.name) == ListMatcher.uniqueKey(value) }) else { throw GatherError.duplicateName }
        return value
    }
    func renameList(_ id: UUID, name: String) throws {
        try transaction { state in
            guard let index = state.lists.firstIndex(where: { $0.id == id }) else { throw GatherError.missingList }
            state.lists[index].name = try Self.validName(name, excluding: id, state: state)
        }
    }
    func deleteList(_ id: UUID) throws {
        try transaction { state in
            guard state.lists.contains(where: { $0.id == id }) else { throw GatherError.missingList }
            state.lists.removeAll { $0.id == id }
        }
    }
    func saveItem(listID: UUID, itemID: UUID? = nil, text: String) throws {
        try transaction { state in
            let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !value.isEmpty else { throw GatherError.emptyText }
            guard let i = state.lists.firstIndex(where: { $0.id == listID }) else { throw GatherError.missingList }
            if let itemID {
                guard let j = state.lists[i].items.firstIndex(where: { $0.id == itemID }) else { throw GatherError.missingList }
                state.lists[i].items[j].text = value
            } else { state.lists[i].items.insert(GatherItem(text: value), at: 0) }
        }
    }
    func deleteItem(listID: UUID, itemID: UUID) throws {
        try transaction { state in
            guard let i = state.lists.firstIndex(where: { $0.id == listID }) else { throw GatherError.missingList }
            state.lists[i].items.removeAll { $0.id == itemID }
        }
    }
    func capture(command: String, requestID: UUID) throws -> CaptureReceipt {
        try transaction { state in
            if let previous = state.receipts.first(where: { $0.requestID == requestID }) { return previous }
            let parsed = try CaptureCommand.parse(command)
            let id = try ListMatcher.match(parsed.listName, in: state.lists)
            guard let index = state.lists.firstIndex(where: { $0.id == id }) else { throw GatherError.missingList }
            let receipt = CaptureReceipt(requestID: requestID, text: parsed.text, listName: state.lists[index].name)
            state.lists[index].items.insert(GatherItem(text: parsed.text), at: 0)
            state.receipts.append(receipt)
            // Bound retry receipts; recent delivery retries are idempotent.
            if state.receipts.count > 200 { state.receipts.removeFirst(state.receipts.count - 200) }
            return receipt
        }
    }
}

extension Notification.Name { static let gatherChanged = Notification.Name("GatherStoreChanged") }
