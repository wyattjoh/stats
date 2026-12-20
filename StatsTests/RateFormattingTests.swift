import AppKit
import Testing

@testable import Stats

@Suite("Rate formatting")
struct RateFormattingTests {
    private let dash = "\u{2012}"

    private let kilo = 1024.0
    private let mega = 1024.0 * 1024
    private let giga = 1024.0 * 1024 * 1024

    @Test("kilobytes are whole numbers, and anything under 1 K rounds to it")
    func kilobytes() {
        #expect(Format.rate(0) == "0K")
        #expect(Format.rate(400) == "0K")
        #expect(Format.rate(600) == "1K")
        #expect(Format.rate(41.5 * kilo) == "42K")
        #expect(Format.rate(512 * kilo) == "512K")
        #expect(Format.rate(999.4 * kilo) == "999K")
    }

    @Test("the K to M boundary switches unit and never shows four digits")
    func kiloMegaBoundary() {
        #expect(Format.rate(999.5 * kilo) == "1.0M")
        #expect(Format.rate(1023 * kilo) == "1.0M")
        #expect(Format.rate(1024 * kilo) == "1.0M")
    }

    @Test("megabytes use one decimal below 10 and whole numbers above")
    func megabytes() {
        #expect(Format.rate(1.5 * mega) == "1.5M")
        #expect(Format.rate(9.94 * mega) == "9.9M")
        #expect(Format.rate(9.96 * mega) == "10M")
        #expect(Format.rate(12.34 * mega) == "12M")
        #expect(Format.rate(512 * mega) == "512M")
    }

    @Test("the M to G boundary switches unit")
    func megaGigaBoundary() {
        #expect(Format.rate(999.4 * mega) == "999M")
        #expect(Format.rate(1023 * mega) == "1.0G")
        #expect(Format.rate(2.5 * giga) == "2.5G")
    }

    @Test("gigabytes cap at three digits")
    func gigabyteCap() {
        #expect(Format.rate(500 * giga) == "500G")
        #expect(Format.rate(5000 * giga) == "999G")
    }

    @Test("negative input clamps to zero")
    func negative() {
        #expect(Format.rate(-5) == "0K")
    }

    @Test("a missing value renders dashes")
    func placeholder() {
        #expect(Format.rate(nil) == "\(dash)\(dash)")
    }

    @Test("no input renders wider than the template that sizes the menubar slot")
    func fitsTemplate() {
        let inputs: [Double?] = [
            nil, -1, 0, 600, 41.5 * kilo, 512 * kilo, 888 * kilo, 999.4 * kilo, 999.5 * kilo,
            1.5 * mega, 8.8 * mega, 9.96 * mega, 88 * mega, 512 * mega, 888 * mega, 999.4 * mega,
            1023 * mega, 8.8 * giga, 500 * giga, 5000 * giga,
        ]
        let font = NSFont.monospacedDigitSystemFont(ofSize: 8.5, weight: .semibold)  // matches MenuBarLabel
        func width(_ text: String) -> CGFloat {
            NSAttributedString(string: text, attributes: [.font: font]).size().width
        }
        let limit = width(Format.rateTemplate)
        #expect(inputs.allSatisfy { width(Format.rate($0)) <= limit })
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
