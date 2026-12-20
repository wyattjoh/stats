import AppKit
import Testing

@testable import Stats

@Suite("Percent formatting")
struct FormattingTests {
    private let figureSpace = "\u{2007}"
    private let figureDash = "\u{2012}"

    @Test("pads whole percentages to three characters plus the percent sign")
    func padding() {
        #expect(Format.percentField(0) == "\(figureSpace)\(figureSpace)0%")
        #expect(Format.percentField(9) == "\(figureSpace)\(figureSpace)9%")
        #expect(Format.percentField(10) == "\(figureSpace)10%")
        #expect(Format.percentField(100) == "100%")
    }

    @Test("rounds to the nearest whole number, half up, so 99.5% shows as 100%")
    func rounding() {
        #expect(Format.percentField(99.5) == "100%")
        #expect(Format.percentField(99.49) == "\(figureSpace)99%")
        #expect(Format.percentField(0.4) == "\(figureSpace)\(figureSpace)0%")
        #expect(Format.percentField(0.5) == "\(figureSpace)\(figureSpace)1%")
    }

    @Test("clamps out-of-range input")
    func clamping() {
        #expect(Format.percentField(-3) == "\(figureSpace)\(figureSpace)0%")
        #expect(Format.percentField(250) == "100%")
    }

    @Test("a missing value renders dashes at the same width")
    func placeholder() {
        #expect(Format.percentField(nil) == "\(figureDash)\(figureDash)\(figureDash)%")
    }

    @Test("every input produces the same character count")
    func fixedCharacterCount() {
        let inputs: [Double?] = [nil, 0, 0.4, 9, 9.5, 10, 55.5, 99, 99.5, 100, -1, 1000]
        let widths = Set(inputs.map { Format.percentField($0).count })
        #expect(widths == [4])
    }

    @Test("every input renders at the same point width in the menubar font")
    func fixedRenderedWidth() {
        let inputs: [Double?] = [nil, 0, 9, 10, 88, 100]
        let widths = Set(inputs.map { renderedWidth(of: Format.percentField($0)) })
        #expect(widths.count == 1)
    }

    private func renderedWidth(of text: String) -> CGFloat {
        let font = NSFont.monospacedDigitSystemFont(ofSize: 13, weight: .medium)  // matches MenuBarLabel
        return NSAttributedString(string: text, attributes: [.font: font]).size().width
    }

    @Test("detail percent is a plain whole number with no padding")
    func detailPercent() {
        #expect(Format.wholePercent(7.2) == "7%")
        #expect(Format.wholePercent(99.5) == "100%")
    }

    @Test("CPU detail row shows the total and the user and system split")
    func cpuDetail() {
        let usage = CPUUsage(percent: 23, userPercent: 15, systemPercent: 8)
        #expect(Format.cpuDetail(usage) == "CPU: 23% (user 15%, system 8%)")
        #expect(Format.cpuDetail(nil) == "CPU: \u{2012}\u{2012}")
    }

    @Test("memory detail row shows used GB of total GB")
    func memoryDetail() {
        let gib: UInt64 = 1 << 30
        let usage = MemoryUsage(usedBytes: gib * 29 / 2, totalBytes: 36 * gib)
        #expect(Format.memoryDetail(usage) == "Memory: 14.5 GB of 36 GB")
        #expect(Format.memoryDetail(nil) == "Memory: \u{2012}\u{2012}")
    }

    @Test("memory detail row rounds used GB to one decimal")
    func memoryDetailRounding() {
        let gib: UInt64 = 1 << 30
        let usage = MemoryUsage(usedBytes: gib * 8 + gib / 25, totalBytes: 16 * gib)  // 8.04 GB
        #expect(Format.memoryDetail(usage) == "Memory: 8.0 GB of 16 GB")
    }

    @Test("Disk detail row shows free of total in decimal units, like Finder")
    func diskDetail() throws {
        let usage = try #require(DiskUsage(totalBytes: 494_384_795_648, availableBytes: 245_812_000_000))
        #expect(Format.diskDetail(usage) == "Disk: 245.81 GB free of 494.38 GB")
        #expect(Format.diskDetail(nil) == "Disk: \u{2012}\u{2012}")
    }

    @Test("Disk detail stays in GB for volumes of 1 TB and larger")
    func diskDetailTerabytes() throws {
        let usage = try #require(DiskUsage(totalBytes: 2_000_000_000_000, availableBytes: 1_234_000_000_000))
        #expect(Format.diskDetail(usage) == "Disk: 1234.00 GB free of 2000.00 GB")
    }

    @Test("CPU detail split always adds up to the shown total")
    func cpuDetailSplitAddsUp() {
        let usage = CPUUsage(percent: 24, userPercent: 15.5, systemPercent: 8.5)
        #expect(Format.cpuDetail(usage) == "CPU: 24% (user 16%, system 8%)")
    }
}
