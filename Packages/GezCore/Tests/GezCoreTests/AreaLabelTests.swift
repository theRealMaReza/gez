import Foundation
import XCTest
@testable import GezCore

/// Phase 20.9: the culture map names each culture and the religion map each
/// faith, once, over its biggest area; small or scattered ones get no name.
final class AreaLabelTests: XCTestCase {
    private func setup() throws -> (World, ProvinceIDMap, MapGeometryData) {
        let session = try GameSession(tag: "TUR", seed: 1453)
        return (session.world, session.idMap, session.geometry)
    }

    func testFaithNamesAreOnePerFaithAndIncludeTheBigOnes() throws {
        let (world, idMap, geometry) = try setup()
        let labels = MapStyling.religionLabels(world: world, idMap: idMap, geometry: geometry)
        let names = labels.map(\.text)
        XCTAssertEqual(Set(names).count, names.count, "one name per faith")
        XCTAssertTrue(names.contains(Religion.catholic.displayName))
        XCTAssertTrue(names.contains(Religion.sunni.displayName))
        XCTAssertTrue(names.contains(Religion.orthodox.displayName))
        for l in labels {
            XCTAssertGreaterThanOrEqual(l.pixelArea, MapStyling.areaLabelMinPixels)
            XCTAssertGreaterThan(l.length, 0)
            // the name sits on its own faith
            if let pid = idMap.province(x: Int(l.x), y: Int(l.y)) {
                XCTAssertEqual(world.provinces.religion[pid.index].displayName, l.text)
            }
        }
        XCTAssertEqual(labels.map(\.pixelArea), labels.map(\.pixelArea).sorted(by: >))
    }

    func testCultureNamesAreOnePerCulture() throws {
        let (world, idMap, geometry) = try setup()
        let labels = MapStyling.cultureLabels(world: world, idMap: idMap, geometry: geometry)
        XCTAssertFalse(labels.isEmpty)
        XCTAssertEqual(Set(labels.map(\.id)).count, labels.count, "one name per culture")
        XCTAssertLessThanOrEqual(labels.count, world.cultures.count)
        for l in labels {
            XCTAssertEqual(l.text, world.cultures.name[l.id])
        }
    }

    func testScatteredAreasGetNoName() throws {
        let (world, idMap, geometry) = try setup()
        let p = world.provinces
        // Key 0 on provinces none of which touch each other (single-province
        // islands all over the map), key 1 everywhere else.
        var keys = [Int](repeating: 1, count: p.count)
        for i in 0..<p.count where !p.neighbors[i].contains(where: { keys[$0.index] == 0 }) {
            keys[i] = 0
        }
        let labels = MapStyling.buildAreaLabels(keys: keys, names: ["Scattered", "Spread"],
                                                world: world, idMap: idMap, geometry: geometry)
        XCTAssertFalse(labels.contains { $0.text == "Scattered" })
        XCTAssertTrue(labels.contains { $0.text == "Spread" })
    }
}
