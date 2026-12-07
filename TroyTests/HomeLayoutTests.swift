import Foundation
import Testing
@testable import Troy

@MainActor
struct HomeLayoutTests {
    private let defaults = UserDefaults(suiteName: "HomeLayoutTests-\(UUID().uuidString)")!

    private func category(_ name: String, _ label: String? = nil) -> HomeCategory {
        HomeCategory(name: name, label: label ?? name.capitalized, sortOrder: nil, channelIds: ["c"], channelLimit: nil, pageSize: nil, daysOfContent: nil)
    }

    private var odysee: [HomeCategory] { [category("featured"), category("tech"), category("gaming")] }

    @Test func defaultsToOwnRowsThenOdyseesOrder() {
        let layout = HomeLayout(defaults: defaults)
        layout.merge(odysee)
        #expect(layout.rows.map(\.id) == ["troy.continueWatching", "featured", "tech", "gaming"])
        #expect(layout.arrange(odysee).map(\.id) == ["featured", "tech", "gaming"])
    }

    @Test func movingAndTurningOffPersist() {
        let layout = HomeLayout(defaults: defaults)
        layout.merge(odysee)
        layout.move("gaming", .top)
        layout.move("featured", .down)
        layout.set("tech", on: false)
        #expect(layout.rows.map(\.id) == ["gaming", "troy.continueWatching", "tech", "featured"])

        let reloaded = HomeLayout(defaults: defaults)
        #expect(reloaded.arrange(odysee).map(\.id) == ["gaming", "featured"])
        #expect(!reloaded.isOn("tech"))
    }

    @Test func movesStopAtTheEnds() {
        let layout = HomeLayout(defaults: defaults)
        layout.merge(odysee)
        layout.move("troy.continueWatching", .up)
        layout.move("gaming", .down)
        #expect(layout.rows.map(\.id) == ["troy.continueWatching", "featured", "tech", "gaming"])
        layout.move("troy.continueWatching", .bottom)
        #expect(layout.rows.last?.id == "troy.continueWatching")
    }

    @Test func newCategoriesAreAddedAndGoneOnesForgotten() {
        let layout = HomeLayout(defaults: defaults)
        layout.merge(odysee)
        layout.set("gaming", on: false)
        layout.merge([category("tech", "Technology"), category("featured"), category("music")])
        #expect(layout.rows.map(\.id) == ["troy.continueWatching", "featured", "tech", "music"])
        #expect(layout.rows.first { $0.id == "tech" }?.label == "Technology")
        #expect(layout.off.isEmpty)
    }

    @Test func everythingOffAndBackOn() {
        let layout = HomeLayout(defaults: defaults)
        layout.merge(odysee)
        layout.setAll(on: false)
        #expect(!layout.showsAnything)
        #expect(layout.arrange(odysee).isEmpty)
        layout.setAll(on: true)
        #expect(layout.shown.count == 4)
    }

    @Test func resetRestoresOdyseesOrder() {
        let layout = HomeLayout(defaults: defaults)
        layout.merge(odysee)
        layout.move("gaming", .top)
        layout.set("featured", on: false)
        // Reset works before Home has loaded in this launch: Odysee's order was saved.
        let reloaded = HomeLayout(defaults: defaults)
        reloaded.reset()
        #expect(reloaded.rows.map(\.id) == ["troy.continueWatching", "featured", "tech", "gaming"])
        #expect(reloaded.off.isEmpty)
    }
}
