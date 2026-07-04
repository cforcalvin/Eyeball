import Foundation
import Testing
@testable import EyeballCore

@Test func byteFormatterFormatsBytes() {
    #expect(ByteFormatter.format(0) == "0 B")
    #expect(ByteFormatter.format(512) == "512 B")
    #expect(ByteFormatter.format(1024) == "1.00 KB")
    #expect(ByteFormatter.format(1536) == "1.50 KB")
}

@Test func byteFormatterFormatsPercent() {
    #expect(ByteFormatter.formatPercent(0) == "0%")
    #expect(ByteFormatter.formatPercent(5.5) == "5.5%")
    #expect(ByteFormatter.formatPercent(100) == "100%")
}
