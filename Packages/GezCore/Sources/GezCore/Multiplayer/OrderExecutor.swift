/// Runs a `PlayerOrder` for one country. The same code runs on every
/// computer in a multiplayer game, so it checks everything again (an army
/// may have died between issuing the order and running it) and touches
/// nothing that belongs to one screen (selection, speed) except for the
/// local player's own orders.
public enum OrderExecutor {
    public static func execute(_ order: PlayerOrder, by country: CountryID, in s: GameSession) -> OrderResult {
        // Run as `country`; put the local player's view back afterwards.
        let saved = s.localViewState()
        s.localPlayerDuringOrder = saved.player
        s.playerCountry = country
        defer {
            s.restoreLocalView(saved, keepSelection: saved.player == country)
            s.localPlayerDuringOrder = nil
        }
        return run(order, country, s)
    }

    // swiftlint:disable:next cyclomatic_complexity function_body_length
    static func run(_ order: PlayerOrder, _ p: CountryID, _ s: GameSession) -> OrderResult {
        let w = s.world
        func province(_ i: Int) -> ProvinceID? { i >= 0 && i < w.provinces.count ? ProvinceID(i) : nil }
        func country(_ i: Int) -> CountryID? { i >= 0 && i < w.countries.count && i != p.index ? CountryID(i) : nil }
        func character(_ i: Int) -> CharacterID? { i >= 0 && i < w.people.characters.count ? CharacterID(i) : nil }
        func ownArmy(_ i: Int, freeOfBattle: Bool = true) -> ArmyID? {
            let a = w.military.armies
            guard i >= 0 && i < a.count && a.alive[i], a.owner[i] == p, !a.isRebel[i] else { return nil }
            let id = ArmyID(Int32(i))
            if freeOfBattle && w.military.isInBattle(id) { return nil }
            return id
        }
        func ownFleet(_ i: Int, freeOfBattle: Bool = true) -> FleetID? {
            let f = w.navy.fleets
            guard i >= 0 && i < f.count && f.alive[i], f.owner[i] == p else { return nil }
            if freeOfBattle && f.battle[i] != nil { return nil }
            return FleetID(i)
        }
        func refusal(_ r: String?) -> OrderResult { r.map { .refused($0) } ?? .done }
        let invalid = OrderResult.refused("No longer possible.")

        switch order {
        // MARK: Provinces, buildings, levies
        case let .build(b, prov):
            guard let pid = province(prov), b >= 0 && b < w.economy.buildingTypes.count else { return invalid }
            return refusal(s.build(BuildingTypeID(b), in: pid)?.reason)
        case let .raiseLevies(prov):
            guard let pid = province(prov) else { return invalid }
            return refusal(s.raiseLevies(in: pid)?.reason)
        case .raiseAllLevies:
            let before = w.military.totalMen(of: p, origin: .levy)
            s.raiseAllLevies()
            return s.world.military.totalMen(of: p, origin: .levy) > before ? .done : .refused("No levies to raise.")
        case .disbandAllLevies:
            guard w.military.totalMen(of: p, origin: .levy) > 0 else { return .refused("No levies raised.") }
            s.disbandLevies()
            return .done
        case let .grantProvince(prov, ch):
            guard let pid = province(prov), let cid = character(ch), w.provinces.owner[pid.index] == p else { return invalid }
            let before = w.provinces.holder[pid.index]
            s.grant(pid, to: cid)
            return s.world.provinces.holder[pid.index] != before ? .done : .refused("Cannot grant this province.")
        case let .revokeProvince(prov):
            guard let pid = province(prov), w.provinces.owner[pid.index] == p,
                  w.provinces.holder[pid.index] != nil else { return invalid }
            s.revoke(pid)
            return .done

        // MARK: Armies
        case let .moveArmy(army, prov):
            guard let aid = ownArmy(army), let dest = province(prov),
                  !w.military.armies.isRetreating[army] else { return invalid }
            s.orderMove(army: aid, to: dest)
            let a = s.world.military.armies
            return (a.province[army] == dest || !a.path[army].isEmpty) ? .done : .refused("No route there.")
        case let .splitArmy(army):
            guard let aid = ownArmy(army), w.military.armies.regiments[army].count >= 2 else { return invalid }
            let before = w.military.armies.count
            s.split(army: aid)
            guard s.world.military.armies.count > before else { return .refused("Cannot split.") }
            return OrderResult(ok: true, value: s.world.military.armies.count - 1)
        case let .mergeArmies(army):
            guard let aid = ownArmy(army) else { return invalid }
            let a = w.military.armies
            let others = w.military.armies(in: a.province[army]).filter {
                $0 != aid && a.owner[Int($0.rawValue)] == p && !a.isRebel[Int($0.rawValue)]
            }
            guard !others.isEmpty else { return .refused("No other army here.") }
            s.mergeArmies(into: aid)
            return OrderResult(ok: true, value: army)
        case let .disbandArmy(army):
            guard let aid = ownArmy(army) else { return invalid }
            s.disband(army: aid)
            return .done
        case let .assignCommander(army, ch):
            guard let aid = ownArmy(army, freeOfBattle: false) else { return invalid }
            if ch < 0 {
                s.assignCommander(nil, to: aid)
                return .done
            }
            guard let cid = character(ch), ArmySystem.commanderCandidates(w, p, date: s.date).contains(cid) else {
                return .refused("Not available as commander.")
            }
            s.assignCommander(cid, to: aid)
            return .done
        case let .recruitProfessional(unit, prov):
            guard let pid = province(prov), unit >= 0 && unit < w.military.unitTypes.count else { return invalid }
            return refusal(s.recruitProfessional(UnitTypeID(UInt8(unit)), in: pid)?.reason)
        case let .hireMercenary(unit, prov):
            guard let pid = province(prov), unit >= 0 && unit < w.military.unitTypes.count else { return invalid }
            let uid = UnitTypeID(UInt8(unit))
            guard w.military.unit(uid).category != .artillery else { return .refused("No artillery mercenaries.") }
            return refusal(s.hireMercenary(uid, in: pid)?.reason)
        case let .assaultFort(prov):
            guard let pid = province(prov) else { return invalid }
            let res = s.assaultFort(in: pid)
            return OrderResult(ok: res.refusalReason == nil, reason: res.refusalReason ?? "",
                               value: res.captured ? 1 : 0, text: assaultText(res))

        // MARK: Navies
        case let .buildShip(ship, prov):
            guard let pid = province(prov), ship >= 0 && ship < w.navy.shipTypes.count else { return invalid }
            return refusal(s.buildShip(ShipTypeID(ship), in: pid)?.reason)
        case let .assignAdmiral(fleet, ch):
            guard let fid = ownFleet(fleet, freeOfBattle: false) else { return invalid }
            if ch < 0 {
                s.assignAdmiral(nil, to: fid)
                return .done
            }
            guard let cid = character(ch) else { return invalid }
            s.assignAdmiral(cid, to: fid)
            return .done
        case let .mergeFleets(fleet):
            guard let fid = ownFleet(fleet) else { return invalid }
            return s.mergeFleets(into: fid) > 0 ? OrderResult(ok: true, value: fleet) : .refused("No other fleet here.")
        case let .splitFleet(fleet):
            guard let fid = ownFleet(fleet) else { return invalid }
            guard let created = s.split(fleet: fid) else { return .refused("Cannot split.") }
            return OrderResult(ok: true, value: created.index)
        case let .moveFleet(fleet, sea):
            guard let fid = ownFleet(fleet, freeOfBattle: false), sea >= 0 && sea < w.seaZones.count else { return invalid }
            return s.orderMoveFleet(fid, toSea: SeaZoneID(sea)) ? .done : .refused("No route there.")
        case let .dockFleet(fleet, port):
            guard let fid = ownFleet(fleet, freeOfBattle: false), let pid = province(port) else { return invalid }
            return s.orderDockFleet(fid, inPort: pid) ? .done : .refused("Cannot dock there.")
        case let .blockadeFleet(fleet, sea):
            guard let fid = ownFleet(fleet, freeOfBattle: false), sea >= 0 && sea < w.seaZones.count else { return invalid }
            return s.orderBlockadeFleet(fid, inSea: SeaZoneID(sea)) ? .done : .refused("Cannot blockade there.")
        case let .transportAndLand(fleet, prov):
            guard let fid = ownFleet(fleet, freeOfBattle: false), let pid = province(prov) else { return invalid }
            return s.orderTransportAndLand(fleet: fid, to: pid) ? .done : .refused("Cannot land there.")
        case let .embarkArmy(army, fleet):
            guard let aid = ownArmy(army), let fid = ownFleet(fleet, freeOfBattle: false) else { return invalid }
            return s.embarkArmy(aid, onto: fid) ? .done : .refused("Cannot embark.")
        case let .disembarkArmy(army, prov):
            let a = w.military.armies
            guard army >= 0 && army < a.count && a.alive[army] && a.owner[army] == p else { return invalid }
            let dest = prov >= 0 ? province(prov) : nil
            if prov >= 0 && dest == nil { return invalid }
            return s.disembarkArmy(ArmyID(Int32(army)), to: dest) ? .done : .refused("Cannot land there.")

        // MARK: Treasury and trade
        case let .setTax(tc, level):
            guard let cls = TaxClass(rawValue: tc), level.isFinite else { return invalid }
            s.setTax(cls, level: level)
            return .done
        case let .borrow(bank, amount):
            guard bank >= 0 && bank < w.finance.banks.count, amount > 0 && amount.isFinite,
                  w.loanRate(BankID(bank), for: p) != nil,
                  w.finance.banks.capital[bank] >= amount else { return .refused("The bank will not lend.") }
            let before = w.finance.loans.count
            s.borrow(from: BankID(bank), amount: amount)
            return s.world.finance.loans.count > before ? .done : .refused("The bank will not lend.")
        case let .repayLoan(loan, bank, principal):
            guard loan >= 0 && loan < w.finance.loans.count else { return invalid }
            let l = w.finance.loans[loan]
            guard l.country == p, l.bank.index == bank, l.principal == principal,
                  w.countries.treasury[p.index] >= l.principal else { return .refused("Cannot repay now.") }
            s.repay(loan: loan)
            return .done
        case .debaseOnce:
            guard GovernmentSystem.canDebase(w, p) else { return .refused("Cannot debase.") }
            return OrderResult(ok: true, amount: s.debaseOnce())
        case let .setDebasing(on):
            if on && (w.countries.bankruptMonthsLeft[p.index] > 0 || !GovernmentSystem.canDebase(w, p)) {
                return .refused("Cannot debase.")
            }
            s.setDebasing(on)
            return .done
        case let .createTradeRoute(good, from, to, volume):
            let eco = w.economy
            guard good >= 0 && good < eco.goods.count, from >= 0 && from < eco.markets.count,
                  to >= 0 && to < eco.markets.count, volume > 0 && volume.isFinite else {
                return .refused("Invalid route selection")
            }
            return refusal(s.createRoute(good: GoodID(good), from: MarketID(from), to: MarketID(to), volume: volume)?.reason)
        case let .cancelTradeRoute(route, good, from, to):
            guard route >= 0 && route < w.economy.routes.count else { return invalid }
            let r = w.economy.routes[route]
            guard r.owner == p, r.good.index == good, r.from.index == from, r.to.index == to else { return invalid }
            s.cancelRoute(route)
            return .done
        case let .setTradeAutomation(percent, mode):
            guard percent >= 0 && percent <= 100, let m = TradeAutoMode(rawValue: mode) else { return invalid }
            s.setTradeAutomation(percent: percent, mode: m)
            return .done
        case let .setTollPolicy(key):
            guard let policy = TollPolicy(rawValue: key) else { return invalid }
            s.setTollPolicy(policy)
            return .done
        case let .toggleEmbargo(c):
            guard let cid = country(c) else { return invalid }
            s.toggleEmbargo(cid)
            return .done

        // MARK: Court and government
        case let .appointCouncil(seat, ch):
            guard let cs = CouncilSeat(rawValue: seat) else { return invalid }
            if ch < 0 {
                s.appoint(cs, nil)
                return .done
            }
            guard let cid = character(ch) else { return invalid }
            s.appoint(cs, cid)
            return .done
        case let .appointNewcomer(seat):
            guard let cs = CouncilSeat(rawValue: seat) else { return invalid }
            s.appointNewcomer(cs)
            return .done
        case let .proposeMarriage(a, b):
            guard let x = character(a), let y = character(b),
                  CharacterSystem.marriageableFamily(w, p, date: s.date).contains(x) else { return invalid }
            if let r = CharacterSystem.marriageRefusal(w, x, y, date: s.date) { return .refused(r.reason) }
            s.propose(x, y)
            return .done
        case .raiseStability:
            let before = w.government.stability[p.index]
            s.raiseStability()
            return s.world.government.stability[p.index] > before ? .done : .refused("Cannot raise stability.")
        case let .changeLaw(area, option):
            let areas = w.government.rules.lawAreas
            guard area >= 0 && area < areas.count, option >= 0 && option < areas[area].options.count else {
                return .refused("Invalid law area or option")
            }
            return refusal(s.changeLaw(area: area, option: option)?.reason)
        case let .changeCourtLanguage(lang):
            guard lang >= 0 && lang < w.languages.count else { return .refused("Invalid court language") }
            return refusal(s.changeCourtLanguage(to: LanguageID(lang))?.reason)
        case let .grantPrivilege(i):
            guard i >= 0 && i < w.government.rules.privileges.count,
                  !w.government.privileges[p.index].contains(i) else { return invalid }
            s.grantPrivilege(i)
            return s.world.government.privileges[p.index].contains(i) ? .done : .refused("Cannot grant.")
        case let .revokePrivilege(i):
            guard i >= 0 && i < w.government.rules.privileges.count,
                  w.government.privileges[p.index].contains(i) else { return invalid }
            s.revokePrivilege(i)
            return s.world.government.privileges[p.index].contains(i) ? .refused("Cannot revoke.") : .done
        case let .adoptReform(option):
            guard let next = GovernmentSystem.nextTier(w, p), option >= 0 && option < next.tier.options.count,
                  w.government.reformProgress[p.index] >= next.tier.cost else { return invalid }
            let before = w.government.reforms[p.index].count
            s.adoptReform(option)
            return s.world.government.reforms[p.index].count > before ? .done : .refused("Cannot adopt.")

        // MARK: Faith, culture, technology
        case let .sendMissionary(prov):
            guard let pid = province(prov) else { return .refused("Invalid province.") }
            return refusal(s.sendMissionary(to: pid)?.reason)
        case let .recallMissionary(prov):
            guard let pid = province(prov) else { return invalid }
            return s.recallMissionary(from: pid) ? .done : invalid
        case let .resolveHussiteQuestion(key):
            guard let choice = HussiteOutcome(rawValue: key) else { return invalid }
            return s.resolveHussiteQuestion(choice) ? .done : invalid
        case let .adoptReformationReligion(key):
            guard let rel = Religion(rawValue: key) else { return invalid }
            return s.adoptReformationReligion(rel) ? .done : invalid
        case let .acceptCulture(c):
            guard c >= 0 && c < w.cultures.count else { return .refused("Invalid culture.") }
            return refusal(s.acceptCulture(CultureID(c))?.reason)
        case let .revokeCulture(c):
            guard c >= 0 && c < w.cultures.count else { return invalid }
            return s.revokeCulture(CultureID(c)) ? .done : invalid
        case let .setTechFocus(key):
            guard let focus = TechFocus(key: key) else { return .refused("Unknown research focus.") }
            return s.setTechFocus(focus) ? .done : .refused("No active country.")
        case let .embraceInstitution(i):
            return refusal(s.embraceInstitution(i)?.reason)

        // MARK: Plague and rebels
        case let .setQuarantine(prov, on):
            guard let pid = province(prov) else { return .refused("Invalid province.") }
            return refusal(s.setQuarantine(in: pid, on: on)?.reason)
        case let .setCordon(prov, on):
            guard let pid = province(prov) else { return .refused("Invalid province.") }
            return refusal(s.setCordon(in: pid, on: on)?.reason)
        case let .concedeToRebels(f):
            return refusal(s.concedeToRebels(faction: f)?.reason)
        case let .sendTroopsAgainstRebels(f):
            return refusal(s.sendTroopsAgainstRebels(faction: f)?.reason)
        case .lowerPeasantTaxes:
            return refusal(s.lowerPeasantTaxes()?.reason)

        // MARK: Events, rulings, missions
        case let .chooseEventOption(instance, option):
            return s.chooseEventOption(instanceID: instance, optionIndex: option) ? .done : invalid
        case .enactHREReform:
            return s.enactNextHREReform() ? .done : .refused("Cannot enact a reform now.")
        case let .proclaimFormable(id):
            return refusal(s.proclaimFormable(id))
        case let .completeMission(key):
            return s.completeMission(key) ? .done : .refused("Mission not ready.")

        // MARK: Diplomacy and war
        case let .toggleAlliance(c):
            guard let cid = country(c) else { return invalid }
            s.toggleAlliance(with: cid)
            return .done
        case let .toggleGuarantee(c):
            guard let cid = country(c) else { return invalid }
            s.toggleGuarantee(with: cid)
            return .done
        case let .toggleNonAggression(c):
            guard let cid = country(c) else { return invalid }
            s.toggleNonAggression(with: cid)
            return .done
        case let .toggleMilitaryAccess(c):
            guard let cid = country(c) else { return invalid }
            s.toggleMilitaryAccess(with: cid)
            return .done
        case let .improveRelations(c):
            guard let cid = country(c) else { return invalid }
            return s.improveRelations(with: cid) ? .done : .refused("No diplomat available.")
        case let .fabricateClaim(prov):
            guard let pid = province(prov) else { return invalid }
            return s.fabricateClaim(on: pid) ? .done : .refused("Cannot fabricate a claim there.")
        case let .recallDiplomat(mission):
            guard mission > 0 else { return invalid }
            return s.recallDiplomat(missionID: mission) ? .done : invalid
        case let .declareWar(target, cbIndex, breakTruce, callAllies):
            guard let tid = country(target) else { return .refused("Invalid target country.") }
            let cbs = w.diplomacy.availableCasusBelli(attacker: p, defender: tid, in: w)
            guard cbIndex >= 0 && cbIndex < cbs.count else { return .refused("Invalid Casus Belli.") }
            let allies = callAllies.compactMap { country($0) }
            switch s.declareWar(on: tid, cb: cbs[cbIndex], breakTruce: breakTruce, callAllies: allies) {
            case .success(let war): return OrderResult(ok: true, text: war.id)
            case .failure(let err): return .refused(err.description)
            }
        case let .callAllyToWar(ally, war):
            guard let aid = country(ally) else { return .refused("Invalid ally.") }
            switch s.callAllyToWar(aid, warID: war) {
            case .accepted: return OrderResult(ok: true, text: "\(w.countries.name[aid.index]) joined the war.")
            case .pending: return OrderResult(ok: true, text: "Call to arms sent to \(w.countries.name[aid.index]).")
            case .declined(let reasons): return .refused(reasons.isEmpty ? "Declined" : reasons.joined(separator: "; "))
            }
        case let .answerCallToArms(war, accept):
            switch s.answerCallToArms(warID: war, accept: accept) {
            case .accepted: return OrderResult(ok: true, text: "Joined the war.")
            case .pending: return .done
            case .declined(let reasons):
                if !accept { return OrderResult(ok: true, text: "Declined the call to arms.") }
                return .refused(reasons.isEmpty ? "Declined" : reasons.joined(separator: "; "))
            }
        case let .interveneInWar(war, sideRaw):
            guard let side = WarSide(rawValue: sideRaw) else { return .refused("Invalid war side.") }
            switch s.interveneInWar(warID: war, side: side) {
            case .valid(let reason): return OrderResult(ok: true, text: reason)
            case .invalid(let reason): return .refused(reason)
            }
        case let .unlockAgeBonus(index):
            switch s.unlockAgeBonus(index) {
            case .valid: return .done
            case .invalid(let reason): return .refused(reason)
            }
        case let .proposePeace(warID, target, provs, indemnity, reparations, subjectMode, release, annul, humiliate, religion):
            guard let war = w.diplomacy.wars.first(where: { $0.id == warID }), war.isParticipant(p) else {
                return .refused("War not found.")
            }
            guard let loser = war.peaceTarget(for: p, requested: target) else {
                return .refused(PeaceTreatyError.notWarLeader.message)
            }
            let demands = PeaceDemand.build(world: w, winner: p, loser: loser, provinceIndices: provs,
                                            indemnity: indemnity, reparations: reparations, subjectMode: subjectMode,
                                            release: release, annul: annul, humiliate: humiliate, changeReligion: religion)
            switch s.proposePeace(PeaceOffer(warID: war.id, winner: p, loser: loser, demands: demands)) {
            case .success(let cost): return OrderResult(ok: true, value: cost)
            case .failure(let err): return .refused(err.message)
            }
        case let .respondToPeace(warID, accept):
            guard let offer = w.diplomacy.pendingPeaceOffers(for: p).first(where: { $0.warID == warID }) else {
                return invalid
            }
            s.respondToPendingPeaceOffer(offer, accept: accept)
            return .done

        // MARK: Plots and intrigue (Phase 23)
        case let .startPlot(kindRaw, targetIdx, targetCountryIdx):
            guard let kind = PlotKind(rawValue: kindRaw),
                  let plotter = w.countries.ruler[p.index],
                  let tid = character(targetIdx),
                  targetCountryIdx >= 0 && targetCountryIdx < w.countries.count else { return invalid }
            let tc = CountryID(targetCountryIdx)
            let res = PlotSystem.startPlot(&s.simulation.world, kind: kind, plotter: plotter, plotterCountry: p, target: tid, targetCountry: tc, date: s.date)
            if let pid = res.plotID {
                s.bumpRevision()
                return OrderResult(ok: true, value: pid)
            }
            return .refused(res.reason ?? "Cannot start plot.")
        case let .abandonPlot(plotID):
            let ok = PlotSystem.abandonPlot(&s.simulation.world, plotID: plotID, by: p)
            if ok { s.bumpRevision() }
            return ok ? .done : invalid
        case let .invitePlotHelper(plotID, helperIdx, bribe, useHook):
            guard let hid = character(helperIdx) else { return invalid }
            if let err = PlotSystem.inviteHelper(&s.simulation.world, plotID: plotID, helper: hid, by: p, bribe: bribe, useHook: useHook, date: s.date) {
                return .refused(err)
            }
            s.bumpRevision()
            return .done
        case let .setSpymasterDig(targetCountryIdx):
            let target: CountryID? = (targetCountryIdx >= 0 && targetCountryIdx < w.countries.count) ? CountryID(targetCountryIdx) : nil
            PlotSystem.setSpymasterDigTarget(&s.simulation.world, country: p, target: target)
            s.bumpRevision()
            return .done
        case let .useHook(hookID, useRaw, plotID):
            guard let use = HookUse(rawValue: useRaw) else { return invalid }
            if let err = PlotSystem.useHook(&s.simulation.world, hookID: hookID, use: use, by: p, plotID: plotID > 0 ? plotID : nil, date: s.date) {
                return .refused(err)
            }
            s.bumpRevision()
            return .done
        case let .resolvePlotDiscovery(discoveryID, punishmentRaw):
            guard let punishment = PlotPunishment(rawValue: punishmentRaw) else { return invalid }
            var rng = s.simulation.random
            if let err = PlotSystem.resolveDiscovery(&s.simulation.world, discoveryID: discoveryID, punishment: punishment, by: p, date: s.date, random: &rng) {
                return .refused(err)
            }
            s.bumpRevision()
            return .done

        // MARK: Spies and espionage (Phase 24)
        case let .startSpyNetwork(targetCountryIdx):
            guard targetCountryIdx >= 0 && targetCountryIdx < w.countries.count else { return invalid }
            let res = SpySystem.startNetwork(&s.simulation.world, from: p, in: CountryID(targetCountryIdx), date: s.date)
            if res.ok {
                s.bumpRevision()
                return .done
            }
            return .refused(res.reason ?? "Cannot start spy network.")
        case let .stopSpyNetwork(targetCountryIdx):
            guard targetCountryIdx >= 0 && targetCountryIdx < w.countries.count else { return invalid }
            let ok = SpySystem.stopNetwork(&s.simulation.world, from: p, in: CountryID(targetCountryIdx))
            if ok { s.bumpRevision() }
            return ok ? .done : invalid
        case let .performSpyAction(actionRaw, targetCountryIdx, provinceIdx, techTrackRaw):
            guard let action = SpyActionKind(rawValue: actionRaw),
                  targetCountryIdx >= 0 && targetCountryIdx < w.countries.count else { return invalid }
            let prov: ProvinceID? = (provinceIdx >= 0 && provinceIdx < w.provinces.count) ? ProvinceID(provinceIdx) : nil
            let track: TechTrack? = (techTrackRaw >= 0) ? TechTrack(rawValue: techTrackRaw) : nil
            var rng = s.simulation.random
            let outcome = SpySystem.performAction(
                action,
                in: &s.simulation.world,
                from: p,
                in: CountryID(targetCountryIdx),
                province: prov,
                techTrack: track,
                date: s.date,
                random: &rng
            )
            if outcome.ok {
                s.bumpRevision()
                return OrderResult(ok: true, value: outcome.caught ? 1 : 0)
            }
            return .refused(outcome.message)

        // MARK: Hand-fought battles
        case .autoResolveBattle, .leadBattle, .battleAction, .finishBattle, .battleTimeout:
            return s.executeBattleOrder(order, by: p)
        }
    }

    public static func assaultText(_ res: AssaultResult) -> String {
        if let refusal = res.refusalReason { return refusal }
        if res.captured { return "Assault captured fort (-\(res.attackerLosses) attackers)" }
        return "Assault repelled (-\(res.attackerLosses) attackers, -\(res.garrisonLosses) garrison)"
    }
}

extension PeaceTreatyError {
    /// Plain text for the screens.
    public var message: String {
        switch self {
        case .warNotFound: return "War not found."
        case .notBelligerents: return "Invalid belligerents."
        case .exceedsMaxCost(let c): return "Demand cost (\(c)%) exceeds 100%."
        case .invalidDemand(let r): return r
        case .rejected(let eval): return "Peace offer refused (score \(eval.score))."
        case .notWarLeader:
            return "Only a war leader can make peace with an enemy's ally; an ally can only ask the enemy leader for white peace."
        }
    }
}

extension PeaceDemand {
    /// Plain words for a demand, for the screens.
    public func text(in world: World) -> String {
        switch self {
        case .cedeProvince(let pid, let to):
            return "Cede \(world.provinces.name[pid.index]) to \(world.countries.name[to.index])"
        case .returnCore(let pid, let to):
            return "Return core \(world.provinces.name[pid.index]) to \(world.countries.name[to.index])"
        case .ducatIndemnity(let amount):
            return "\(Int(amount)) Ducats Indemnity"
        case .warReparations:
            return "War Reparations (10% income, 10 years)"
        case .makeVassal:
            return "Force Vassalization"
        case .makeTributary:
            return "Force Tributary"
        case .annulTreaty(let with):
            return "Annul treaties with \(world.countries.name[with.index])"
        case .releaseNation(let country):
            return "Release \(world.countries.name[country.index])"
        case .changeReligion:
            return "Adopt our faith"
        case .humiliate:
            return "Humiliate"
        case .statusQuo:
            return "Status quo (keep occupied cores and claims)"
        }
    }

    /// Builds a peace offer's demands from the Peace window's choices
    /// (moved here from the Godot bridge so every computer builds the same list).
    public static func build(world w: World, winner: CountryID, loser: CountryID, provinceIndices: [Int],
                             indemnity: Double, reparations: Bool, subjectMode: Int,
                             release: [Int], annul: [Int],
                             humiliate: Bool = false, changeReligion: Bool = false) -> [PeaceDemand] {
        var demands: [PeaceDemand] = []
        let provs = Array(Set(provinceIndices.filter { $0 >= 0 && $0 < w.provinces.count && w.provinces.owner[$0] == loser })).sorted()
        for p in provs { demands.append(.cedeProvince(province: ProvinceID(p), to: winner)) }
        if reparations { demands.append(.warReparations) }
        if indemnity > 0 { demands.append(.ducatIndemnity(amount: indemnity)) }
        if subjectMode == 1 { demands.append(.makeVassal) } else if subjectMode == 2 { demands.append(.makeTributary) }
        let others: ([Int]) -> [Int] = { list in
            Array(Set(list.filter { $0 >= 0 && $0 < w.countries.count && $0 != loser.index && $0 != winner.index })).sorted()
        }
        for c in others(release) { demands.append(.releaseNation(country: CountryID(c))) }
        for c in others(annul) { demands.append(.annulTreaty(with: CountryID(c))) }
        if changeReligion { demands.append(.changeReligion) }
        if humiliate { demands.append(.humiliate) }
        return demands
    }
}
