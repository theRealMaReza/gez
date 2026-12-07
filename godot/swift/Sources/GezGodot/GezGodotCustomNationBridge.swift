import Foundation
import GezCore

// Phase 27 part 2: Custom nation catalog, flag lookup, budget evaluation,
// player-folder reusable design files, and custom-nation game launch bridge.

extension GezGodotController {

    /// JSON catalog of every selectable option (religions, cultures, culture families,
    /// languages, governments, ranks, traits, regional mission trees, flag shapes/patterns/charges,
    /// budget presets, and curated heraldic colour palette).
    public func customNationCatalogJSON() -> String {
        let baseWorld = session?.world ?? Scenario1453.makeWorld()
        let catalog = CustomNationCatalog.build(from: baseWorld)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        guard let data = try? encoder.encode(catalog),
              let str = String(data: data, encoding: .utf8) else {
            return "{}"
        }
        return str
    }

    /// Evaluates a `CustomNationDesign` JSON against the base 1453 world, returning
    /// its itemised point budget breakdown, achievement eligibility, and validation errors.
    public func evaluateCustomNationDesign(_ designJSON: String) -> [String: Any] {
        let baseWorld = Scenario1453.makeWorld()
        let design: CustomNationDesign
        do {
            design = try CustomNationDesign.fromJSONString(designJSON)
        } catch {
            return [
                "valid": false,
                "errors": ["Invalid custom nation data: \(error.localizedDescription)"],
                "totalPoints": 0,
                "budgetLimit": 200,
                "isWithinBudget": false,
                "isAchievementEligible": false
            ]
        }

        let breakdown = CustomNationBudget.calculate(design, in: baseWorld)
        let errors = CustomNationValidator.validate(design, in: baseWorld).map(\.description)
        return [
            "valid": errors.isEmpty,
            "errors": errors,
            "provincesCost": breakdown.provincesCost,
            "rankCost": breakdown.rankCost,
            "rulerSkillsCost": breakdown.rulerSkillsCost,
            "heirSkillsCost": breakdown.heirSkillsCost,
            "traitsCost": breakdown.traitsCost,
            "techCost": breakdown.techCost,
            "baselineAdminTech": breakdown.regionalBaselineTech.admin,
            "baselineDipTech": breakdown.regionalBaselineTech.dip,
            "baselineMilTech": breakdown.regionalBaselineTech.mil,
            "totalPoints": breakdown.totalPoints,
            "budgetLimit": breakdown.budgetLimit ?? -1,
            "provinceCount": breakdown.provinceCount,
            "provinceLimit": breakdown.provinceLimit ?? -1,
            "isWithinBudget": breakdown.isWithinSelectedBudget,
            "isAchievementEligible": breakdown.isAchievementEligible
        ]
    }

    /// Returns the `CustomFlagDesign` JSON for a custom nation tag in the active world,
    /// or `""` if `tag` is a standard 1453 country.
    public func countryCustomFlagJSON(tag: String) -> String {
        guard let w = session?.world else { return "" }
        let upper = tag.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard let design = w.customNations.first(where: { $0.tag == upper }) else {
            return ""
        }
        return design.flag.toJSONString()
    }

    /// Lists saved `.geznation` design files in the player's own CustomNations folder.
    public func listSavedCustomNationDesigns(in directory: URL? = nil) -> [[String: Any]] {
        let dir: URL
        if let directory {
            dir = directory
        } else if let defaultDir = try? CustomNationStore.defaultDirectory() {
            dir = defaultDir
        } else {
            return []
        }
        return CustomNationStore.list(in: dir).map { entry in
            [
                "filename": entry.url.lastPathComponent,
                "path": entry.url.path,
                "name": entry.design.name,
                "tag": entry.design.tag,
                "religion": entry.design.religion.displayName,
                "cultureKey": entry.design.cultureKey,
                "provinceCount": entry.design.provinceIndices.count,
                "designJson": (try? entry.design.toJSONString()) ?? "{}"
            ]
        }
    }

    /// Saves a `CustomNationDesign` JSON into the player's own CustomNations folder.
    public func saveCustomNationDesign(_ designJSON: String, in directory: URL? = nil) -> [String: Any] {
        do {
            let design = try CustomNationDesign.fromJSONString(designJSON)
            let dir = try directory ?? CustomNationStore.defaultDirectory()
            let url = try CustomNationStore.save(design, in: dir)
            return [
                "ok": true,
                "filename": url.lastPathComponent,
                "path": url.path,
                "error": ""
            ]
        } catch {
            return [
                "ok": false,
                "filename": "",
                "path": "",
                "error": error.localizedDescription
            ]
        }
    }

    /// Deletes a saved `.geznation` file by filename in the player's CustomNations folder.
    public func deleteSavedCustomNationDesign(filename: String, in directory: URL? = nil) -> Bool {
        let safe = URL(fileURLWithPath: filename).lastPathComponent
        guard safe.hasSuffix(".\(CustomNationStore.fileExtension)"),
              let dir = try? directory ?? CustomNationStore.defaultDirectory() else {
            return false
        }
        let target = dir.appendingPathComponent(safe)
        return (try? CustomNationStore.delete(at: target)) != nil
    }

    /// Starts a new single-player game with the custom nation design and plays as it.
    public func startNewGameWithCustomNation(
        designJSON: String,
        aiSettingKey: String = AIBehaviourSetting.historical.rawValue,
        fogOfWar: Bool = true,
        ironman: Bool = false
    ) -> [String: Any] {
        guard let s = session else {
            return ["ok": false, "tag": "", "error": "No active game session."]
        }
        let baseWorld = Scenario1453.makeWorld()
        var design: CustomNationDesign
        do {
            design = try CustomNationDesign.fromJSONString(designJSON)
        } catch {
            return ["ok": false, "tag": "", "error": "Invalid custom nation data: \(error.localizedDescription)"]
        }
        if design.tag.isEmpty {
            design.tag = CustomNationValidator.nextAvailableTag(in: baseWorld)
        }
        let errors = CustomNationValidator.validate(design, in: baseWorld)
        if let first = errors.first {
            return ["ok": false, "tag": "", "error": first.description]
        }
        let setting = AIBehaviourSetting(rawValue: aiSettingKey.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()) ?? .historical
        s.startNewGame(
            tag: design.tag,
            aiSetting: setting,
            fogOfWar: fogOfWar,
            ironman: ironman,
            customNations: [design]
        )
        townIconsRevision &+= 1
        return [
            "ok": true,
            "tag": design.tag,
            "withinBudget": s.isCustomNationWithinBudget,
            "error": ""
        ]
    }

    // MARK: - Phase 27 part 3: Ruler & Heir Looks (Phase 29 Genes + Live 3D Portrait Preview)

    /// Deterministically rolls culture-matched 36 diploid genes via `GameRandom` for "Roll again".
    public func rollCustomCharacterGenes(cultureKey: String, seed: Int) -> [String: Any] {
        let baseWorld = session?.world ?? Scenario1453.makeWorld()
        let cid = baseWorld.cultures.id(forKey: cultureKey) ?? CultureID(0)
        let family = cid.index < baseWorld.cultures.count ? baseWorld.cultures.family[cid.index] : "western"
        let uSeed = seed > 0 ? UInt64(seed) : 1453
        let rolled = CustomCharacterLooks.roll(cultureFamily: family, seed: uSeed)
        return [
            "cultureFamily": family,
            "nextSeed": Int(rolled.nextSeed & 0x7FFF_FFFF),
            "maternalGenes": rolled.maternal.map { Int($0) },
            "paternalGenes": rolled.paternal.map { Int($0) },
            "genes": rolled.expressed.map { Int($0) },
            "sliders": rolled.sliders
        ]
    }

    /// Builds a `Portrait3D.gd`-compatible dictionary for live 3D ruler/heir preview in the designer.
    public func buildCustomCharacterPortraitData(
        characterJSON: String,
        cultureKey: String,
        religionKey: String,
        rankKey: String,
        isHeir: Bool
    ) -> [String: Any] {
        let baseWorld = session?.world ?? Scenario1453.makeWorld()
        let character: CustomCharacterDesign
        if let data = characterJSON.data(using: .utf8),
           let decoded = try? JSONDecoder().decode(CustomCharacterDesign.self, from: data)
        {
            character = decoded
        } else {
            character = CustomCharacterDesign()
        }
        let religion = Religion(rawValue: religionKey) ?? .catholic
        let rank = GovernmentRank(rawValue: rankKey) ?? .duchy
        return CustomCharacterLooks.portraitPreviewPayload(
            character: character,
            cultureKey: cultureKey,
            religion: religion,
            rank: rank,
            isHeir: isHeir,
            in: baseWorld
        )
    }

    /// Applies slider changes (JSON `{sliderKey: 0..255}`) onto a `CustomCharacterDesign`'s genes
    /// and returns the updated maternal, paternal, and expressed gene arrays.
    public func applyCustomCharacterSliders(
        characterJSON: String,
        cultureKey: String,
        slidersJSON: String
    ) -> [String: Any] {
        let baseWorld = session?.world ?? Scenario1453.makeWorld()
        let cid = baseWorld.cultures.id(forKey: cultureKey) ?? CultureID(0)
        let family = cid.index < baseWorld.cultures.count ? baseWorld.cultures.family[cid.index] : "western"
        let character: CustomCharacterDesign
        if let data = characterJSON.data(using: .utf8),
           let decoded = try? JSONDecoder().decode(CustomCharacterDesign.self, from: data)
        {
            character = decoded
        } else {
            character = CustomCharacterDesign()
        }
        var overrides: [String: Int] = [:]
        if let sData = slidersJSON.data(using: .utf8),
           let decoded = try? JSONDecoder().decode([String: Int].self, from: sData)
        {
            overrides = decoded
        }
        let basePair = character.resolvedGenes(cultureFamily: family)
        let updated = CustomCharacterLooks.applyingSliders(
            overrides,
            toMaternal: basePair.maternal,
            paternal: basePair.paternal
        )
        return [
            "maternalGenes": updated.maternal.map { Int($0) },
            "paternalGenes": updated.paternal.map { Int($0) },
            "genes": updated.expressed.map { Int($0) },
            "sliders": CustomCharacterLooks.sliderValues(from: updated.expressed)
        ]
    }

    // MARK: - Phase 27 part 4: Random flag (GameRandom) & province lookup for Designer UI

    /// Deterministically rolls a random flag through `GameRandom`.
    public func rollCustomFlag(seed: Int) -> [String: Any] {
        var rng = GameRandom(seed: seed > 0 ? UInt64(seed) : 1453)
        let shapes = CustomFlagShape.allCases
        let patterns = CustomFlagPattern.allCases
        let charges = CustomFlagCharge.allCases
        let palette = CustomNationCatalog.defaultPalette

        let shape = shapes[Int(rng.next() % UInt64(shapes.count))]
        let pattern = patterns[Int(rng.next() % UInt64(patterns.count))]
        let charge = charges[Int(rng.next() % UInt64(charges.count))]
        let i1 = Int(rng.next() % UInt64(palette.count))
        var i2 = Int(rng.next() % UInt64(palette.count))
        if i2 == i1 { i2 = (i1 + 3) % palette.count }
        var i3 = Int(rng.next() % UInt64(palette.count))
        if i3 == i1 || i3 == i2 { i3 = (i2 + 5) % palette.count }

        let flag = CustomFlagDesign(
            shape: shape,
            pattern: pattern,
            charge: charge,
            primaryColor: palette[i1].rgb,
            secondaryColor: palette[i2].rgb,
            chargeColor: palette[i3].rgb
        )
        let nextSeed = Int(rng.next() & 0x7FFF_FFFF)
        return [
            "flagJson": flag.toJSONString(),
            "nextSeed": max(1, nextSeed)
        ]
    }

    /// Returns province details for the Custom Nation Designer (hover tooltip & picked-land list).
    public func customNationProvinceInfo(provinceIndex: Int) -> [String: Any] {
        let w = Scenario1453.makeWorld()
        guard provinceIndex >= 0 && provinceIndex < w.provinces.count else {
            return ["valid": false]
        }
        let p = ProvinceID(provinceIndex)
        let dev = w.provinces.development[provinceIndex]
        let ownerID = w.provinces.owner[provinceIndex]
        let ownerTag = ownerID.map { w.countries.tag[$0.index] } ?? ""
        let ownerName = ownerID.map { w.countries.name[$0.index] } ?? "Uncolonised"
        let ownerCount = ownerID.map { w.provinces(ownedBy: $0).count } ?? 0
        let cultID = w.provinces.majorityCulture[provinceIndex]
        let cultName = cultID.index < w.cultures.count ? w.cultures.name[cultID.index] : ""
        let relName = w.provinces.religion[provinceIndex].displayName
        let lp = w.provinces.labelPoint[provinceIndex]
        return [
            "valid": true,
            "provinceIndex": provinceIndex,
            "name": w.provinces.name[provinceIndex],
            "state": w.stateName(of: p),
            "development": dev,
            "cost": CustomNationBudget.provinceCost(development: dev),
            "religion": relName,
            "culture": cultName,
            "ownerTag": ownerTag,
            "ownerName": ownerName,
            "ownerProvinceCount": ownerCount,
            "labelX": lp.x,
            "labelY": lp.y
        ]
    }

    /// Looks up the province at map pixel `(mapX, mapY)` for Designer map clicking/hovering.
    public func customNationProvinceAt(mapX: Int, mapY: Int) -> [String: Any] {
        guard let s = session, let p = s.idMap.province(x: mapX, y: mapY) else {
            return ["valid": false]
        }
        return customNationProvinceInfo(provinceIndex: p.index)
    }

    /// Searches 1453 provinces by name or state for the Land tab's "Find province…" popup.
    public func searchProvincesForCustomNation(query: String, limit: Int = 20) -> [[String: Any]] {
        let w = Scenario1453.makeWorld()
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        var out: [[String: Any]] = []
        for idx in 0..<w.provinces.count {
            guard w.provinces.owner[idx] != nil else { continue }
            let name = w.provinces.name[idx]
            let state = w.stateName(of: ProvinceID(idx))
            if q.isEmpty || name.lowercased().contains(q) || state.lowercased().contains(q) {
                let dev = w.provinces.development[idx]
                let lp = w.provinces.labelPoint[idx]
                out.append([
                    "provinceIndex": idx,
                    "name": name,
                    "state": state,
                    "development": dev,
                    "cost": CustomNationBudget.provinceCost(development: dev),
                    "labelX": lp.x,
                    "labelY": lp.y
                ])
                if out.count >= limit { break }
            }
        }
        return out
    }
}
