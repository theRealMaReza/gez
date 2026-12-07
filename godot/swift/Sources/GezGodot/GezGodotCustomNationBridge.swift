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
}
