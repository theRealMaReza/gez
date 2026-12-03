import Foundation
import XCTest
@testable import GezCore

/// Phase 20.9: occupied provinces carry their occupier's colour (or the
/// rebels' red) for the stripes on the political map.
final class OccupationMapTests: XCTestCase {
    func testOccupierColoursFollowWhoHoldsTheProvince() throws {
        var world = Scenario1453.makeWorld()
        let ven = try XCTUnwrap(world.countries.id(forTag: "VEN"))
        let tur = try XCTUnwrap(world.countries.id(forTag: "TUR"))
        let capital = try XCTUnwrap(world.countries.capital[ven.index])

        // At peace in 1453 nothing is striped, and water and wasteland never are.
        let calm = MapStyling.occupierColors(world: world)
        XCTAssertEqual(calm.count, world.provinces.count + 2)
        XCTAssertNil(calm[0])
        XCTAssertNil(calm[1])
        XCTAssertNil(calm[capital.index + 2])

        // Venice held by the Ottomans: Ottoman colour.
        world.provinces.occupiedBy[capital.index] = tur
        let held = MapStyling.occupierColors(world: world)
        XCTAssertEqual(held[capital.index + 2], MapStyling.pack(world.countries.color[tur.index]))

        // Taken back by its owner: no stripes.
        world.provinces.occupiedBy[capital.index] = ven
        XCTAssertNil(MapStyling.occupierColors(world: world)[capital.index + 2])
        world.provinces.occupiedBy[capital.index] = nil

        // A risen rebel army standing in a province: the rebels' red.
        let army = try XCTUnwrap((0..<world.military.armies.count).first(where: {
            world.military.armies.alive[$0] && world.provinces.owner[world.military.armies.province[$0].index] != nil
        }))
        let where_ = world.military.armies.province[army].index
        var faction = RebelFaction(id: 99, country: world.provinces.owner[where_]!, kind: .peasants)
        faction.armies = [army]
        world.unrest.factions.append(faction)
        XCTAssertNil(MapStyling.occupierColors(world: world)[where_ + 2], "rebels not yet risen")
        world.unrest.factions[world.unrest.factions.count - 1].risen = true
        XCTAssertEqual(MapStyling.occupierColors(world: world)[where_ + 2], MapStyling.rebelOccupier)
    }
}
