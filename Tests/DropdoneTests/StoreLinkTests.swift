import XCTest

/// Saving when items.json is a link to a file that does not exist yet.
final class StoreLinkTests: XCTestCase {
    private var fileURL: URL!

    override func setUp() {
        super.setUp()
        fileURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathComponent("items.json")
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: fileURL.deletingLastPathComponent())
        super.tearDown()
    }

    func testSavingKeepsLinkToFileThatDoesNotExistYet() throws {
        let folder = fileURL.deletingLastPathComponent()
        let realFile = folder.appendingPathComponent("synced").appendingPathComponent("list.json")
        try FileManager.default.createDirectory(
            at: realFile.deletingLastPathComponent(), withIntermediateDirectories: true
        )
        // A relative link counts from the folder it is in.
        try FileManager.default.createSymbolicLink(atPath: fileURL.path, withDestinationPath: "synced/list.json")

        Store(fileURL: fileURL).add(title: "new")

        let attributes = try FileManager.default.attributesOfItem(atPath: fileURL.path)
        XCTAssertEqual(attributes[.type] as? FileAttributeType, .typeSymbolicLink)
        XCTAssertTrue(FileManager.default.fileExists(atPath: realFile.path))
        XCTAssertEqual(Store(fileURL: fileURL).items.map(\.title), ["new"])
    }

    func testLinkInsideLinkedFolderCreatesTheRightFile() throws {
        // The app folder is a link too, so ".." must count from the real folder.
        let base = fileURL.deletingLastPathComponent()
        let realFolder = base.appendingPathComponent("deep").appendingPathComponent("app")
        try FileManager.default.createDirectory(at: realFolder, withIntermediateDirectories: true)
        let appFolder = base.appendingPathComponent("linked")
        try FileManager.default.createSymbolicLink(at: appFolder, withDestinationURL: realFolder)
        let linkedURL = appFolder.appendingPathComponent("items.json")
        try FileManager.default.createSymbolicLink(atPath: linkedURL.path, withDestinationPath: "../list.json")

        Store(fileURL: linkedURL).add(title: "new")

        let realFile = base.appendingPathComponent("deep").appendingPathComponent("list.json")
        XCTAssertTrue(FileManager.default.fileExists(atPath: realFile.path))
        XCTAssertEqual(Store(fileURL: linkedURL).items.map(\.title), ["new"])
    }

    func testItemsAreStillSavedWhenLinkedFolderIsMissing() throws {
        // The link points to a folder that is gone, like one on a drive that is not plugged in.
        let folder = fileURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try FileManager.default.createSymbolicLink(
            at: fileURL, withDestinationURL: folder.appendingPathComponent("gone").appendingPathComponent("list.json")
        )

        Store(fileURL: fileURL).add(title: "new")

        XCTAssertEqual(Store(fileURL: fileURL).items.map(\.title), ["new"])
    }
}
