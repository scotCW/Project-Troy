import Foundation
import Observation

/// The order of Home's rows and which are switched off, chosen in Settings and kept on this Apple TV.
/// Rows are Odysee's categories plus Troy's own (Continue Watching; later Following).
@Observable
final class HomeLayout {
    struct Row: Codable, Hashable, Identifiable {
        let id: String
        var label: String
    }

    static let continueWatching = Row(id: "troy.continueWatching", label: "Continue Watching")
    /// Troy's own rows, in their default order, ahead of Odysee's.
    static let ownRows = [continueWatching]

    /// Every known row, in the viewer's order.
    private(set) var rows: [Row]
    private(set) var off: Set<String>
    /// Odysee's own order for its categories, from the last merge, for Reset.
    private var odyseeOrder: [Row]
    @ObservationIgnored private let defaults: UserDefaults
    private static let key = "homeLayout"
    /// Everything this type keeps in UserDefaults.
    static let storedKeys = [key]

    private struct Stored: Codable {
        var rows: [Row]
        var off: Set<String>
        var odyseeOrder: [Row]?
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let stored = defaults.data(forKey: Self.key).flatMap { try? JSONDecoder().decode(Stored.self, from: $0) }
        rows = stored?.rows ?? Self.ownRows
        off = stored?.off ?? []
        odyseeOrder = stored?.odyseeOrder ?? []
        // A newer Troy may add rows of its own.
        for row in Self.ownRows where !rows.contains(where: { $0.id == row.id }) { rows.insert(row, at: 0) }
    }

    /// Takes in Odysee's current categories: updates labels, adds new ones at the end (switched on),
    /// and forgets ones Odysee no longer has.
    func merge(_ categories: [HomeCategory]) {
        let current = Dictionary(categories.map { ($0.id, $0.label) }, uniquingKeysWith: { first, _ in first })
        let own = Set(Self.ownRows.map(\.id))
        var merged = rows.compactMap { row -> Row? in
            if own.contains(row.id) { return row }
            return current[row.id].map { Row(id: row.id, label: $0) }
        }
        let known = Set(merged.map(\.id))
        merged += categories.filter { !known.contains($0.id) }.map { Row(id: $0.id, label: $0.label) }
        let order = categories.map { Row(id: $0.id, label: $0.label) }
        guard merged != rows || order != odyseeOrder else { return }
        rows = merged
        odyseeOrder = order
        off = off.filter { id in merged.contains { $0.id == id } }
        save()
    }

    func isOn(_ id: String) -> Bool { !off.contains(id) }

    /// Rows switched on, in order.
    var shown: [Row] { rows.filter { isOn($0.id) } }
    var showsAnything: Bool { !shown.isEmpty }

    /// Odysee's categories to show, in the viewer's order.
    func arrange(_ categories: [HomeCategory]) -> [HomeCategory] {
        let byID = Dictionary(categories.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        return shown.compactMap { byID[$0.id] }
    }

    func set(_ id: String, on: Bool) {
        if on { off.remove(id) } else { off.insert(id) }
        save()
    }

    func setAll(on: Bool) {
        off = on ? [] : Set(rows.map(\.id))
        save()
    }

    enum Move { case up, down, top, bottom }

    func move(_ id: String, _ move: Move) {
        guard let index = rows.firstIndex(where: { $0.id == id }) else { return }
        let target = switch move {
        case .up: max(index - 1, 0)
        case .down: min(index + 1, rows.count - 1)
        case .top: 0
        case .bottom: rows.count - 1
        }
        guard target != index else { return }
        let row = rows.remove(at: index)
        rows.insert(row, at: target)
        save()
    }

    /// Troy's rows first, then Odysee's in Odysee's order, all switched on.
    func reset() {
        rows = Self.ownRows + odyseeOrder
        off = []
        save()
    }

    /// As on a fresh install: Odysee's order, all on, nothing saved until Odysee's categories next load.
    func eraseAll() {
        reset()
        defaults.removeObject(forKey: Self.key)
    }

    private func save() {
        if let data = try? JSONEncoder().encode(Stored(rows: rows, off: off, odyseeOrder: odyseeOrder)) {
            defaults.set(data, forKey: Self.key)
        }
    }
}
