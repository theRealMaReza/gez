import XCTest
import Foundation
@testable import GezCore

/// Phase 19: the campaign's maths must give the same bits on Mac, Windows
/// and Linux, or multiplayer games drift apart. These tests run on all
/// three in CI, so a "golden" bit pattern that passes everywhere proves the
/// three computers agree.
final class DetMathTests: XCTestCase {
    func testExpLogPowMatchSystemMathsClosely() {
        var rng = GameRandom(seed: 19)
        for _ in 0..<5_000 {
            let x = Double.random(in: -700...700, using: &rng)
            let e = DetMath.exp(x)
            XCTAssertEqual(e, exp(x), accuracy: exp(x) * 1e-14)
            let y = Double.random(in: 1e-300...1e300, using: &rng)
            XCTAssertEqual(DetMath.log(y), log(y), accuracy: max(1e-14, abs(log(y)) * 1e-14))
        }
        for b in stride(from: 0.01, through: 10.0, by: 0.37) {
            XCTAssertEqual(DetMath.pow(0.5, b), pow(0.5, b), accuracy: 1e-14)
        }
        for x in stride(from: -1.0, through: 1.0, by: 0.01) {
            XCTAssertEqual(DetMath.asin(x), asin(x), accuracy: 1e-12)
        }
    }

    func testEdgeCases() {
        XCTAssertEqual(DetMath.exp(0), 1)
        XCTAssertEqual(DetMath.exp(1000), .infinity)
        XCTAssertEqual(DetMath.exp(-1000), 0)
        XCTAssertEqual(DetMath.log(1), 0)
        XCTAssertEqual(DetMath.log(0), -.infinity)
        XCTAssertTrue(DetMath.log(-1).isNaN)
        XCTAssertEqual(DetMath.pow(0.5, 0), 1)
        XCTAssertEqual(DetMath.pow(0, 2), 0)
        XCTAssertEqual(DetMath.asin(2), DetMath.halfPi)
    }

    /// Exact bit patterns, the same on every platform.
    func testGoldenBits() {
        XCTAssertEqual(DetMath.exp(0.0693 * 61.0).bitPattern, 0x4051_220B_66CC_A7A5)
        XCTAssertEqual(DetMath.exp(-3.25).bitPattern, 0x3FA3_DA36_8521_902B)
        XCTAssertEqual(DetMath.exp(10.0).bitPattern, 0x40D5_829D_CF95_055F)
        XCTAssertEqual(DetMath.log(0.5).bitPattern, 0xBFE6_2E42_FEFA_39EF)
        XCTAssertEqual(DetMath.log(3.0).bitPattern, 0x3FF1_93EA_7AAD_030B)
        XCTAssertEqual(DetMath.log(1e-5).bitPattern, 0xC027_069E_2AA2_AA5B)
        XCTAssertEqual(DetMath.pow(0.5, 1.0 / 37.0).bitPattern, 0x3FEF_67F6_47B0_3F66)
        XCTAssertEqual(DetMath.asin(0.3).bitPattern, 0x3FD3_8015_9E14_F6FE)
        // Constantinople to Venice, as markets and armies measure it.
        let d = MarketModel.km(GeoPoint(latitude: 41.0082, longitude: 28.9784),
                                GeoPoint(latitude: 45.4408, longitude: 12.3155))
        XCTAssertEqual(d.bitPattern, 0x4096_6806_44F4_20A4)
    }
}
