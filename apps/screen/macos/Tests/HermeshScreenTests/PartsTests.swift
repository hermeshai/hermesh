import Foundation
import XCTest
@testable import hermesh_screen

final class PartsTests: XCTestCase {
    private func page(_ seed: UInt8) -> Planes {
        let p = Planes(1920, 1200)
        for r in 0 ..< 1200 { for x in 0 ..< 1920 { p.y[r * 1920 + x] = UInt8(truncatingIfNeeded: (r / 8 &* 7 &+ x / 8 &* 13) &* Int(seed)) } }
        return p
    }
    private func kind(_ m: Data?) -> Character? { m.map { Character(UnicodeScalar($0[0])) } }
    private func right(_ m: Data) -> [Int] { let v = m[9 ..< 13].reduce(UInt32(0)) { $0 << 8 | UInt32($1) }; return (0 ..< 32).filter { v & 1 << UInt32($0) != 0 } }

    /// The part looked at comes first and gets sharp first; then the rest; then there is nothing to say.
    func testWhatIsLookedAtComesFirst() {
        let parts = Parts(width: 1920, height: 1200), a = page(1)
        parts.view = CGRect(x: 0, y: 0.5, width: 0.5, height: 0.25)
        let near: Set = [12, 14, 16]
        var kinds = "", messages = 0, firstOutside = 0
        while let m = parts.next(a, at: 1, now: 1, bps: 300_000), messages < 200 {
            messages += 1; kinds.append(kind(m)!)
            if firstOutside == 0, !Set(right(m)).isSubset(of: near) { firstOutside = messages }
        }
        XCTAssertEqual(Set(kinds), ["p"])
        XCTAssertGreaterThan(firstOutside, 3, "the rest came before what is looked at was sharp")
        XCTAssertLessThan(messages, 200)
    }

    /// A page is kept as another comes, and shown again at once when it is back; words are offered between.
    func testKeepsPagesAndSaysTheirWords() {
        let parts = Parts(width: 1920, height: 1200), a = page(1), b = page(3)
        while parts.next(a, at: 1, now: 1, bps: 5_000_000) != nil {}
        XCTAssertFalse(parts.wantsWords(300_000))
        XCTAssertEqual(kind(parts.next(b, at: 10_000_000, now: 10_000_000, bps: 300_000)), "s")
        XCTAssertEqual(kind(parts.next(b, at: 10_000_000, now: 10_000_000, bps: 300_000)), "p")
        XCTAssertTrue(parts.wantsWords(300_000))
        XCTAssertFalse(parts.wantsWords(800_000))
        parts.offer(words: Data([1]), at: 1) // of the page before
        XCTAssertEqual(kind(parts.next(b, at: 10_000_000, now: 10_100_000, bps: 300_000)), "p")
        parts.offer(words: Data([2]), at: 10_000_000)
        let w = parts.next(b, at: 10_000_000, now: 10_200_000, bps: 300_000)
        XCTAssertEqual(kind(w), "w"); XCTAssertEqual(w?.last, 2)
        while parts.next(b, at: 10_000_000, now: 10_300_000, bps: 5_000_000) != nil {}
        XCTAssertEqual(kind(parts.next(a, at: 20_000_000, now: 20_000_000, bps: 300_000)), "s")
        let back = parts.next(a, at: 20_000_000, now: 20_000_000, bps: 300_000)
        XCTAssertEqual(kind(back), "r"); XCTAssertEqual(right(back!).count, 24)
        XCTAssertNil(parts.next(a, at: 20_000_000, now: 20_000_000, bps: 300_000))
    }
}
