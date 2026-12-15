import AppKit
import XCTest
@testable import Visor

/// ⌘P prints the image as it is on screen, as large as the paper allows.
@MainActor
final class PrintTests: XCTestCase {
    /// A printed sheet, drawn at one pixel per point.
    private struct Sheet {
        let width: Int
        let height: Int
        let pixels: [UInt8]

        /// The color at a point given as fractions of the sheet, from its top left corner.
        private func color(_ x: Double, _ y: Double) -> (red: UInt8, green: UInt8, blue: UInt8) {
            let column = min(width - 1, Int(Double(width) * x)), row = min(height - 1, Int(Double(height) * y))
            let at = (row * width + column) * 4
            return (pixels[at], pixels[at + 1], pixels[at + 2])
        }

        func isRed(_ x: Double, _ y: Double) -> Bool {
            let c = color(x, y)
            return c.red > 200 && c.green < 60 && c.blue < 60
        }

        func isBlue(_ x: Double, _ y: Double) -> Bool {
            let c = color(x, y)
            return c.blue > 200 && c.red < 60 && c.green < 60
        }

        func isBlank(_ x: Double, _ y: Double) -> Bool {
            let c = color(x, y)
            return c.red > 240 && c.green > 240 && c.blue > 240
        }
    }

    private func scratchFolder() throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("VisorPrintTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }

    /// Runs the job into a PDF, without the sheet, and draws its only page.
    private func printed(_ operation: NSPrintOperation, in folder: URL) throws -> Sheet {
        let output = folder.appendingPathComponent("printed-\(UUID().uuidString).pdf")
        operation.showsPrintPanel = false
        operation.showsProgressPanel = false
        operation.printInfo.jobDisposition = .save
        operation.printInfo.dictionary()[NSPrintInfo.AttributeKey.jobSavingURL] = output
        XCTAssertTrue(operation.run())

        let document = try XCTUnwrap(CGPDFDocument(output as CFURL))
        XCTAssertEqual(document.numberOfPages, 1)
        let page = try XCTUnwrap(document.page(at: 1))
        let box = page.getBoxRect(.mediaBox)
        let sideways = page.rotationAngle % 180 != 0
        let width = Int((sideways ? box.height : box.width).rounded()), height = Int((sideways ? box.width : box.height).rounded())
        let context = try XCTUnwrap(CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                                              space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                              bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        let whole = CGRect(x: 0, y: 0, width: width, height: height)
        context.setFillColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1))
        context.fill(whole)
        context.concatenate(page.getDrawingTransform(.mediaBox, rect: whole, rotate: 0, preserveAspectRatio: true))
        context.drawPDFPage(page)
        let data = try XCTUnwrap(context.data).assumingMemoryBound(to: UInt8.self)
        return Sheet(width: width, height: height, pixels: Array(UnsafeBufferPointer(start: data, count: width * height * 4)))
    }

    private func item(_ action: Selector) -> NSMenuItem {
        NSMenuItem(title: "", action: action, keyEquivalent: "")
    }

    func testPrintIsInTheFileMenu() throws {
        let file = try XCTUnwrap(NSApp.mainMenu?.item(withTitle: "File")?.submenu)
        let print = try XCTUnwrap(file.item(withTitle: "Print…"))
        XCTAssertEqual(print.action, #selector(ImageWindowController.printImage(_:)))
        XCTAssertEqual(print.keyEquivalent, "p")
        XCTAssertEqual(print.keyEquivalentModifierMask, .command)
        let preview = try XCTUnwrap(file.item(withTitle: "Open in Preview"))
        XCTAssertEqual(preview.keyEquivalentModifierMask, [.command, .shift], "⇧⌘P stays with Preview")
    }

    func testFitKeepsTheShapeAndFillsOneSide() {
        let wide = PrintedImageView.fit(CGSize(width: 4000, height: 2000), into: CGSize(width: 1000, height: 800))
        XCTAssertEqual(wide, CGSize(width: 1000, height: 500))
        let small = PrintedImageView.fit(CGSize(width: 10, height: 40), into: CGSize(width: 800, height: 500))
        XCTAssertEqual(small, CGSize(width: 125, height: 500), "a small image is enlarged to the paper")
        XCTAssertEqual(PrintedImageView.fit(.zero, into: CGSize(width: 800, height: 500)), .zero)
    }

    /// A wide image goes on a landscape sheet and fills it from side to side,
    /// even when it has fewer pixels than the sheet has points.
    func testAWideImageFillsALandscapeSheet() throws {
        let folder = try scratchFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let operation = ImagePrinter.operation(for: TestImages.halves(width: 400, height: 200), orientation: .identity, title: "wide")
        XCTAssertEqual(operation.jobTitle, "wide")
        let sheet = try printed(operation, in: folder)
        XCTAssertGreaterThan(sheet.width, sheet.height)
        XCTAssertTrue(sheet.isRed(0.25, 0.5))
        XCTAssertTrue(sheet.isBlue(0.75, 0.5))
        XCTAssertTrue(sheet.isRed(0.08, 0.5), "the image reaches the sides of the sheet")
        XCTAssertTrue(sheet.isBlue(0.92, 0.5), "the image reaches the sides of the sheet")
        XCTAssertTrue(sheet.isBlank(0.5, 0.03), "its shape is kept: paper is left above it")
        XCTAssertTrue(sheet.isBlank(0.5, 0.97), "its shape is kept: paper is left below it")
    }

    /// Rotate Right sends the left edge to the top, on paper as on screen.
    func testATurnedImageIsPrintedTurned() throws {
        let folder = try scratchFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let image = TestImages.halves(width: 400, height: 200)
        let sheet = try printed(ImagePrinter.operation(for: image, orientation: .rotateRight, title: "turned"), in: folder)
        XCTAssertGreaterThan(sheet.height, sheet.width, "a tall image goes on a portrait sheet")
        XCTAssertTrue(sheet.isRed(0.5, 0.25))
        XCTAssertTrue(sheet.isBlue(0.5, 0.75))

        let left = try printed(ImagePrinter.operation(for: image, orientation: .rotateLeft, title: "turned"), in: folder)
        XCTAssertTrue(left.isBlue(0.5, 0.25))
        XCTAssertTrue(left.isRed(0.5, 0.75))
    }

    func testAMirroredImageIsPrintedMirrored() throws {
        let folder = try scratchFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let image = TestImages.halves(width: 400, height: 200)
        let sheet = try printed(ImagePrinter.operation(for: image, orientation: .flipHorizontal, title: "mirrored"), in: folder)
        XCTAssertGreaterThan(sheet.width, sheet.height)
        XCTAssertTrue(sheet.isBlue(0.25, 0.5))
        XCTAssertTrue(sheet.isRed(0.75, 0.5))
    }

    /// The sheet's scale makes the image smaller around the centre of the paper.
    func testScaleShrinksTheImageAroundTheCentre() throws {
        let folder = try scratchFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let operation = ImagePrinter.operation(for: TestImages.halves(width: 400, height: 200), orientation: .identity, title: "half")
        operation.printInfo.scalingFactor = 0.5
        let sheet = try printed(operation, in: folder)
        XCTAssertGreaterThan(sheet.width, sheet.height)
        XCTAssertTrue(sheet.isBlank(0.15, 0.5))
        XCTAssertTrue(sheet.isRed(0.35, 0.5))
        XCTAssertTrue(sheet.isBlue(0.65, 0.5))
        XCTAssertTrue(sheet.isBlank(0.85, 0.5))
        XCTAssertTrue(sheet.isBlank(0.5, 0.2))
        XCTAssertTrue(sheet.isBlank(0.5, 0.8))
    }

    /// From a window: the file's own pixels, upright (EXIF) and then turned
    /// as the view is.
    func testPrintsTheImageOnScreen() throws {
        let folder = try scratchFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        // Stored wide with red on the left; orientation 6 shows it turned
        // clockwise: tall, with red on top.
        let url = folder.appendingPathComponent("turned.tiff")
        XCTAssertTrue(TestImages.write(TestImages.halves(width: 400, height: 200), to: url, orientation: 6))

        let controller = ImageWindowController(cascadeFrom: nil)
        let print = item(#selector(ImageWindowController.printImage(_:)))
        XCTAssertFalse(controller.validateMenuItem(print), "nothing to print before an image is open")
        XCTAssertNil(controller.printOperation())

        let shown = expectation(description: "image on screen")
        controller.onDisplay = { _ in shown.fulfill() }
        controller.open(url)
        defer { controller.window?.close() }
        wait(for: [shown], timeout: 10)
        XCTAssertTrue(controller.validateMenuItem(print))

        let operation = try XCTUnwrap(controller.printOperation())
        XCTAssertEqual(operation.jobTitle, "turned.tiff")
        let upright = try printed(operation, in: folder)
        XCTAssertGreaterThan(upright.height, upright.width)
        XCTAssertTrue(upright.isRed(0.5, 0.25))
        XCTAssertTrue(upright.isBlue(0.5, 0.75))

        controller.rotateRight(nil)
        let turned = try printed(try XCTUnwrap(controller.printOperation()), in: folder)
        XCTAssertGreaterThan(turned.width, turned.height)
        XCTAssertTrue(turned.isBlue(0.25, 0.5))
        XCTAssertTrue(turned.isRed(0.75, 0.5))
    }

    /// While a sheet is open the menu leaves the image alone, so the arrows
    /// and ⌘⌫ work in the sheet's fields instead of changing or trashing it.
    func testNothingActsOnTheImageUnderASheet() throws {
        let folder = try scratchFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appendingPathComponent("image.tiff")
        XCTAssertTrue(TestImages.write(TestImages.halves(width: 400, height: 200), to: url))

        let controller = ImageWindowController(cascadeFrom: nil)
        let shown = expectation(description: "image on screen")
        controller.onDisplay = { _ in shown.fulfill() }
        controller.open(url)
        defer { controller.window?.close() }
        wait(for: [shown], timeout: 10)

        let actions = [#selector(ImageWindowController.printImage(_:)), #selector(ImageWindowController.moveToTrash(_:)),
                       #selector(ImageWindowController.rotateRight(_:)), #selector(ImageWindowController.copy(_:))]
        for action in actions { XCTAssertTrue(controller.validateMenuItem(item(action)), "\(action)") }

        let window = try XCTUnwrap(controller.window)
        let sheet = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 240, height: 120), styleMask: [.titled],
                             backing: .buffered, defer: true)
        sheet.isReleasedWhenClosed = false
        window.beginSheet(sheet)
        XCTAssertNotNil(window.attachedSheet)
        for action in actions { XCTAssertFalse(controller.validateMenuItem(item(action)), "\(action)") }
        window.endSheet(sheet)
        XCTAssertNil(window.attachedSheet)
        XCTAssertTrue(controller.validateMenuItem(item(#selector(ImageWindowController.printImage(_:)))))
    }
}
