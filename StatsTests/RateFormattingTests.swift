import AppKit
import Testing

@testable import Stats

@Suite("Rate formatting")
struct RateFormattingTests {
    private let space = "\u{2007}"
    private let dash = "\u{2012}"
    private let punctuation = "\u{2008}"
    private let kilo = 1024.0
    private let mega = 1024.0 * 1024
    private let giga = 1024.0 * 1024 * 1024

    @Test("kilobytes are whole numbers padded to three digits")
    func kilobytes() {
        #expect(Format.rateField(0) == "\(space)\(space)0\(punctuation)K")
        #expect(Format.rateField(1) == "\(space)\(space)0\(punctuation)K")
        #expect(Format.rateField(512 * kilo) == "512\(punctuation)K")
        #expect(Format.rateField(42 * kilo) == "\(space)42\(punctuation)K")
    }

    @Test("rounds to the nearest whole kilobyte")
    func kilobyteRounding() {
        #expect(Format.rateField(41.5 * kilo) == "\(space)42\(punctuation)K")
        #expect(Format.rateField(41.4 * kilo) == "\(space)41\(punctuation)K")
        #expect(Format.rateField(999.4 * kilo) == "999\(punctuation)K")
    }

    @Test("the K to M boundary switches to one decimal and never shows four digits")
    func kiloMegaBoundary() {
        #expect(Format.rateField(999.5 * kilo) == "\(space)1.0M")
        #expect(Format.rateField(1000 * kilo) == "\(space)1.0M")
        #expect(Format.rateField(1023 * kilo) == "\(space)1.0M")
        #expect(Format.rateField(1024 * kilo) == "\(space)1.0M")
    }

    @Test("megabytes use one decimal below 100 and whole numbers above")
    func megabytes() {
        #expect(Format.rateField(1.5 * mega) == "\(space)1.5M")
        #expect(Format.rateField(12.34 * mega) == "12.3M")
        #expect(Format.rateField(99.94 * mega) == "99.9M")
        #expect(Format.rateField(99.96 * mega) == "100\(punctuation)M")
        #expect(Format.rateField(512 * mega) == "512\(punctuation)M")
    }

    @Test("the M to G boundary switches unit")
    func megaGigaBoundary() {
        #expect(Format.rateField(999.4 * mega) == "999\(punctuation)M")
        #expect(Format.rateField(1023 * mega) == "\(space)1.0G")
        #expect(Format.rateField(2.5 * giga) == "\(space)2.5G")
    }

    @Test("gigabytes cap at three digits")
    func gigabyteCap() {
        #expect(Format.rateField(500 * giga) == "500\(punctuation)G")
        #expect(Format.rateField(5000 * giga) == "999\(punctuation)G")
    }

    @Test("negative input clamps to zero")
    func negative() {
        #expect(Format.rateField(-5) == Format.rateField(0))
    }

    @Test("a missing value renders dashes at the same width")
    func placeholder() {
        #expect(Format.rateField(nil) == "\(dash)\(dash)\(dash)\(punctuation)\(dash)")
    }

    private var inputs: [Double?] {
        [
            nil, -1, 0, 1, 1023, 1024, 41.5 * kilo, 512 * kilo, 999.4 * kilo, 999.5 * kilo,
            1000 * kilo, 1023 * kilo, 1024 * kilo, 1.5 * mega, 12.34 * mega, 99.94 * mega,
            99.96 * mega, 512 * mega, 999.4 * mega, 1023 * mega, 2.5 * giga, 99.96 * giga,
            500 * giga, 5000 * giga,
        ]
    }

    @Test("every input produces the same character count")
    func fixedCharacterCount() {
        #expect(Set(inputs.map { Format.rateField($0).count }) == [5])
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

    @Test("the field is its number followed by its unit")
    func partsJoin() {
        for input in inputs {
            let parts = Format.rateParts(input)
            #expect(Format.rateField(input) == parts.number + parts.unit)
        }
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
