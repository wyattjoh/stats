import AppKit
import Testing

@testable import Stats

@Suite("Rate formatting")
struct RateFormattingTests {
    private let space = "\u{2007}"
    private let dash = "\u{2012}"
    private let punctuation = "\u{2008}"
    /// The inline field as drawn: the number followed by its unit.
    private func rateField(_ bytesPerSecond: Double?) -> String {
        let parts = Format.rateParts(bytesPerSecond)
        return parts.number + parts.unit
    }

    private let kilo = 1024.0
    private let mega = 1024.0 * 1024
    private let giga = 1024.0 * 1024 * 1024

    @Test("bytes are whole numbers padded to three digits")
    func bytes() {
        #expect(rateField(0) == "\(space)\(space)0\(punctuation) B/s")
        #expect(rateField(42) == "\(space)42\(punctuation) B/s")
        #expect(rateField(512) == "512\(punctuation) B/s")
        #expect(rateField(999.4) == "999\(punctuation) B/s")
    }

    @Test("the B to KB boundary switches to one decimal and never shows four digits")
    func byteKiloBoundary() {
        #expect(rateField(999.5) == "\(space)1.0KB/s")
        #expect(rateField(1023) == "\(space)1.0KB/s")
        #expect(rateField(1024) == "\(space)1.0KB/s")
    }

    @Test("kilobytes use one decimal below 100 and whole numbers above")
    func kilobytes() {
        #expect(rateField(1.5 * kilo) == "\(space)1.5KB/s")
        #expect(rateField(42 * kilo) == "42.0KB/s")
        #expect(rateField(99.96 * kilo) == "100\(punctuation)KB/s")
        #expect(rateField(512 * kilo) == "512\(punctuation)KB/s")
    }

    @Test("the KB to MB boundary switches unit")
    func kiloMegaBoundary() {
        #expect(rateField(999.4 * kilo) == "999\(punctuation)KB/s")
        #expect(rateField(999.5 * kilo) == "\(space)1.0MB/s")
        #expect(rateField(1023 * kilo) == "\(space)1.0MB/s")
        #expect(rateField(1024 * kilo) == "\(space)1.0MB/s")
    }

    @Test("megabytes use one decimal below 100 and whole numbers above")
    func megabytes() {
        #expect(rateField(1.5 * mega) == "\(space)1.5MB/s")
        #expect(rateField(12.34 * mega) == "12.3MB/s")
        #expect(rateField(99.94 * mega) == "99.9MB/s")
        #expect(rateField(99.96 * mega) == "100\(punctuation)MB/s")
        #expect(rateField(512 * mega) == "512\(punctuation)MB/s")
    }

    @Test("the MB to GB boundary switches unit")
    func megaGigaBoundary() {
        #expect(rateField(999.4 * mega) == "999\(punctuation)MB/s")
        #expect(rateField(1023 * mega) == "\(space)1.0GB/s")
        #expect(rateField(2.5 * giga) == "\(space)2.5GB/s")
    }

    @Test("gigabytes cap at three digits")
    func gigabyteCap() {
        #expect(rateField(500 * giga) == "500\(punctuation)GB/s")
        #expect(rateField(5000 * giga) == "999\(punctuation)GB/s")
    }

    @Test("negative input clamps to zero")
    func negative() {
        #expect(rateField(-5) == rateField(0))
    }

    @Test("a missing value renders dashes at the same width")
    func placeholder() {
        #expect(rateField(nil) == "\(dash)\(dash)\(dash)\(punctuation) B/s")
    }

    private var inputs: [Double?] {
        [
            nil, -1, 0, 1, 512, 999.4, 999.5, 1023, 1024, 1.5 * kilo, 41.5 * kilo, 512 * kilo, 999.4 * kilo, 999.5 * kilo,
            1000 * kilo, 1023 * kilo, 1024 * kilo, 1.5 * mega, 12.34 * mega, 99.94 * mega,
            99.96 * mega, 512 * mega, 999.4 * mega, 1023 * mega, 2.5 * giga, 99.96 * giga,
            500 * giga, 5000 * giga,
        ]
    }

    @Test("every input produces the same character count")
    func fixedCharacterCount() {
        #expect(Set(inputs.map { rateField($0).count }) == [8])
    }

    @Test("every input renders at the same point width as the menubar label draws it")
    func fixedRenderedWidth() {
        // Mirrors MenuBarLabel: the number in monospaced digits, the unit in a monospaced face.
        let number = NSFont.monospacedDigitSystemFont(ofSize: 13, weight: .medium)
        let unit = NSFont.monospacedSystemFont(ofSize: 13, weight: .medium)
        func width(_ text: String, _ font: NSFont) -> CGFloat {
            NSAttributedString(string: text, attributes: [.font: font]).size().width
        }
        let widths = inputs.map { input -> CGFloat in
            let parts = Format.rateParts(input)
            return width(parts.number, number) + width(parts.unit, unit)
        }
        let spread = (widths.max() ?? 0) - (widths.min() ?? 0)
        #expect(spread < 0.01)
    }

    @Test("detail rates use full units")
    func detailRates() {
        #expect(Format.rateDetail(0) == "0 B/s")
        #expect(Format.rateDetail(512) == "512 B/s")
        #expect(Format.rateDetail(340 * kilo) == "340.0 KB/s")
        #expect(Format.rateDetail(1.5 * mega) == "1.5 MB/s")
        #expect(Format.rateDetail(2.25 * giga) == "2.3 GB/s")
    }

    @Test("detail rates carry into the next unit instead of showing 1024")
    func detailBoundary() {
        #expect(Format.rateDetail(1023) == "1023 B/s")
        #expect(Format.rateDetail(1023.6) == "1.0 KB/s")
        #expect(Format.rateDetail(1023.96 * kilo) == "1.0 MB/s")
    }

    @Test("the network detail row names the interface with both rates")
    func detailRow() {
        let reading = NetworkReading.rate(
            NetworkRate(interface: "en0", receivedPerSecond: 1.5 * mega, sentPerSecond: 340 * kilo))
        #expect(
            Format.networkDetail(reading) == "Network: en0 \u{2193} 1.5 MB/s \u{2191} 340.0 KB/s")
    }

    @Test("the network detail row says Offline, or dashes while measuring")
    func detailRowStates() {
        #expect(Format.networkDetail(.offline) == "Network: Offline")
        #expect(
            Format.networkDetail(.measuring(interface: "en0"))
                == "Network: en0 \u{2193} \(dash)\(dash) \u{2191} \(dash)\(dash)")
        #expect(Format.networkDetail(.measuring(interface: nil)) == "Network: \(dash)\(dash)")
    }
}
