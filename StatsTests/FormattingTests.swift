import AppKit
import Testing

@testable import Stats

@Suite("Percent formatting")
struct FormattingTests {
    private let figureDash = "\u{2012}"

    @Test("shows whole percentages with the percent sign")
    func wholeNumbers() {
        #expect(Format.percent(0) == "0%")
        #expect(Format.percent(9) == "9%")
        #expect(Format.percent(10) == "10%")
        #expect(Format.percent(100) == "100%")
    }

    @Test("rounds to the nearest whole number, half up, so 99.5% shows as 100%")
    func rounding() {
        #expect(Format.percent(99.5) == "100%")
        #expect(Format.percent(99.49) == "99%")
        #expect(Format.percent(0.4) == "0%")
        #expect(Format.percent(0.5) == "1%")
    }

    @Test("clamps out-of-range input")
    func clamping() {
        #expect(Format.percent(-3) == "0%")
        #expect(Format.percent(250) == "100%")
    }

    @Test("a missing value renders dashes")
    func placeholder() {
        #expect(Format.percent(nil) == "\(figureDash)\(figureDash)%")
    }

    @Test("no input renders wider than the template that sizes the menubar slot")
    func fitsTemplate() {
        let inputs: [Double?] = [nil, 0, 0.4, 9, 9.5, 10, 55.5, 88, 99, 99.5, 100, -1, 1000]
        let limit = renderedWidth(of: Format.percentTemplate)
        #expect(inputs.allSatisfy { renderedWidth(of: Format.percent($0)) <= limit })
    }

    private func renderedWidth(of text: String) -> CGFloat {
        let font = NSFont.monospacedDigitSystemFont(ofSize: 11, weight: .semibold)  // matches MenuBarLabel
        return NSAttributedString(string: text, attributes: [.font: font]).size().width
    }

    @Test("CPU detail row shows the total and the user and system split")
    func cpuDetail() {
        let usage = CPUUsage(userPercent: 15, systemPercent: 8)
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
        let usage = CPUUsage(userPercent: 15.5, systemPercent: 8.5)
        #expect(Format.cpuDetail(usage) == "CPU: 24% (user 16%, system 8%)")
    }
}
