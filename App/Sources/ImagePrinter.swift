import AppKit

/// Printing with macOS's own print sheet: one image, one sheet of paper.
@MainActor
enum ImagePrinter {
    /// A print job for `image` turned and mirrored by `orientation`, on paper
    /// that starts out the same shape as the image (landscape for a wide one).
    /// The paper, its orientation and the scale can be changed in the sheet.
    static func operation(for image: CGImage, orientation: ViewOrientation, title: String) -> NSPrintOperation {
        let view = PrintedImageView(image: image, orientation: orientation)
        let info = NSPrintInfo.shared.copy() as! NSPrintInfo
        info.orientation = view.shownSize.width > view.shownSize.height ? .landscape : .portrait
        // The view is the whole sheet of paper and keeps the image inside
        // what the printer can reach, so the job has no margins of its own.
        info.topMargin = 0
        info.bottomMargin = 0
        info.leftMargin = 0
        info.rightMargin = 0
        let operation = NSPrintOperation(view: view, printInfo: info)
        operation.jobTitle = title
        operation.printPanel.options.formUnion([.showsPaperSize, .showsOrientation, .showsScaling])
        return operation
    }
}

/// The sheet of paper being printed: as large as the paper the print sheet
/// says at the time, with the image as large as the printable area allows,
/// centred. A small image is enlarged to fill the paper too.
final class PrintedImageView: NSView {
    private let image: CGImage
    private let orientation: ViewOrientation
    /// Where the image goes on the paper, in the view's coordinates.
    private(set) var imageRect = CGRect.zero

    init(image: CGImage, orientation: ViewOrientation) {
        self.image = image
        self.orientation = orientation
        super.init(frame: .zero)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    /// Size of the image as printed (after turning), in pixels.
    var shownSize: CGSize {
        let (_, width, height) = orientation.drawTransform(width: image.width, height: image.height)
        return CGSize(width: width, height: height)
    }

    // MARK: Pagination

    // Always one page. macOS asks again each time the paper, its orientation
    // or the scale change in the sheet, and the image is laid out again.
    override func knowsPageRange(_ range: NSRangePointer) -> Bool {
        if let info = NSPrintOperation.current?.printInfo { layOut(for: info) }
        range.pointee = NSRange(location: 1, length: 1)
        return true
    }

    override func rectForPage(_ page: Int) -> NSRect {
        if let info = NSPrintOperation.current?.printInfo { layOut(for: info) }
        return bounds
    }

    /// The view is the whole sheet, corner to corner.
    override func locationOfPrintRect(_ rect: NSRect) -> NSPoint { .zero }

    /// Makes the view the size of the paper and fits the image into the
    /// area the printer can mark. macOS applies the sheet's scale to
    /// everything the view draws, so the view is measured in scaled points:
    /// at 50 % the image comes out half the size, still centred.
    func layOut(for info: NSPrintInfo) {
        let scale = info.scalingFactor > 0 ? info.scalingFactor : 1
        let paper = info.paperSize
        var printable = info.imageablePageBounds.intersection(CGRect(origin: .zero, size: paper))
        if printable.isEmpty { printable = CGRect(origin: .zero, size: paper) }
        setFrameSize(NSSize(width: paper.width / scale, height: paper.height / scale))
        let fitted = Self.fit(shownSize, into: printable.size)
        imageRect = CGRect(x: printable.midX / scale - fitted.width / 2, y: printable.midY / scale - fitted.height / 2,
                           width: fitted.width, height: fitted.height)
    }

    /// The largest size with the shape of `size` that fits in `area`.
    static func fit(_ size: CGSize, into area: CGSize) -> CGSize {
        guard size.width > 0, size.height > 0 else { return .zero }
        let scale = min(area.width / size.width, area.height / size.height)
        return CGSize(width: size.width * scale, height: size.height * scale)
    }

    // MARK: Drawing

    override func draw(_ dirtyRect: NSRect) {
        guard let context = NSGraphicsContext.current?.cgContext, !imageRect.isEmpty else { return }
        Self.draw(image, orientation: orientation, in: imageRect, context: context)
    }

    /// Draws `image`, turned and mirrored by `orientation`, filling `rect`
    /// of a context with y pointing up.
    static func draw(_ image: CGImage, orientation: ViewOrientation, in rect: CGRect, context: CGContext) {
        let (turn, width, height) = orientation.drawTransform(width: image.width, height: image.height)
        context.saveGState()
        context.interpolationQuality = .high
        context.translateBy(x: rect.minX, y: rect.minY)
        context.scaleBy(x: rect.width / CGFloat(width), y: rect.height / CGFloat(height))
        context.concatenate(turn)
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        context.restoreGState()
    }
}
