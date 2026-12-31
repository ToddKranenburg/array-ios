import XCTest
@testable import GatherCore

final class GatherCoreTests: XCTestCase {
    var directory: URL!
    var store: GatherStore!
    override func setUpWithError() throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        store = GatherStore(url: directory.appendingPathComponent("lists.json"))
    }
    override func tearDownWithError() throws {
        if FileManager.default.fileExists(atPath: directory.path) { try FileManager.default.removeItem(at: directory) }
    }
    func testUniqueNamesAndRename() throws {
        let id = try store.createList(" Business   Ideas ")
        XCTAssertThrowsError(try store.createList("business ideas"))
        try store.renameList(id, name: "Business ideas")
        let other = try store.createList("Books")
        XCTAssertThrowsError(try store.renameList(other, name: "BUSINESS IDEAS"))
        XCTAssertEqual(try store.snapshot().lists.count, 2)
    }
    func testCRUDPersistsMultilineAndOrder() throws {
        let id = try store.createList("Ideas")
        try store.saveItem(listID: id, text: "First\nwith details")
        try store.saveItem(listID: id, text: "Second")
        let reopened = GatherStore(url: store.url)
        var list = try XCTUnwrap(reopened.snapshot().lists.first)
        XCTAssertEqual(list.items.map(\.text), ["Second", "First\nwith details"])
        let itemID = list.items[0].id
        try reopened.saveItem(listID: id, itemID: itemID, text: "Revised")
        list = try XCTUnwrap(store.snapshot().lists.first)
        XCTAssertEqual(list.items[0].id, itemID)
        try store.deleteItem(listID: id, itemID: itemID)
        XCTAssertEqual(try store.snapshot().lists[0].items.count, 1)
        try store.deleteList(id)
        XCTAssertTrue(try store.snapshot().lists.isEmpty)
    }
    func testFuzzyAndAmbiguousNames() throws {
        let business = GatherList(name: "Business Ideas")
        XCTAssertEqual(try ListMatcher.match("business idea", in: [business]), business.id)
        XCTAssertThrowsError(try ListMatcher.match("startup concepts", in: [business]))
        XCTAssertThrowsError(try ListMatcher.match("business idea", in: [business, GatherList(name: "Business Idea A")]))
        XCTAssertThrowsError(try ListMatcher.match("cat", in: [GatherList(name: "Car")]))
        XCTAssertThrowsError(try ListMatcher.match("a b", in: [GatherList(name: "A-B"), GatherList(name: "A B")]))
    }
    func testCaptureParsesPreservesTextAndDeduplicatesRetry() throws {
        _ = try store.createList("Business Ideas")
        let request = UUID()
        let command = "Add a neighborhood tool library to my list business idea."
        let first = try store.capture(command: command, requestID: request)
        let second = try store.capture(command: command, requestID: request)
        XCTAssertEqual(first, second)
        XCTAssertEqual(first.text, "a neighborhood tool library")
        XCTAssertEqual(first.listName, "Business Ideas")
        XCTAssertEqual(try store.snapshot().lists[0].items.count, 1)
    }
    func testFailedCaptureMakesNoChanges() throws {
        _ = try store.createList("Business Ideas")
        let original = try Data(contentsOf: store.url)
        XCTAssertThrowsError(try store.capture(command: "Add milk to my list Groceries", requestID: UUID()))
        XCTAssertThrowsError(try store.capture(command: "a thought without a destination", requestID: UUID()))
        XCTAssertEqual(try Data(contentsOf: store.url), original)
    }
    func testCorruptDataIsNotSilentlyOverwritten() throws {
        _ = try store.createList("Ideas")
        let damaged = Data("broken json".utf8)
        try damaged.write(to: store.url)
        XCTAssertThrowsError(try store.createList("Books"))
        XCTAssertEqual(try Data(contentsOf: store.url), damaged)
    }
    func testWriteFailureNeverReturnsConfirmation() throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let blocker = directory.appendingPathComponent("not-a-directory")
        try Data("blocked".utf8).write(to: blocker)
        let invalid = GatherStore(url: blocker.appendingPathComponent("lists.json"))
        XCTAssertThrowsError(try invalid.createList("Ideas"))
    }
    func testConcurrentCaptureDoesNotLoseItems() throws {
        _ = try store.createList("Ideas")
        let failures = FailureCounter()
        DispatchQueue.concurrentPerform(iterations: 40) { i in
            do { _ = try self.store.capture(command: "Add idea \(i) to my list Ideas", requestID: UUID()) }
            catch { failures.increment() }
        }
        XCTAssertEqual(failures.value, 0)
        XCTAssertEqual(try store.snapshot().lists[0].items.count, 40)
    }
}

private final class FailureCounter {
    private let lock = NSLock()
    private var count = 0
    var value: Int { lock.lock(); defer { lock.unlock() }; return count }
    func increment() { lock.lock(); defer { lock.unlock() }; count += 1 }
}
