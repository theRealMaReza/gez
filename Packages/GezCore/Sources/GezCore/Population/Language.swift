/// Unique index into `World.languages`.
public struct LanguageID: Hashable, Sendable, Codable {
    public let index: Int
    public init(_ index: Int) { self.index = index }
}

/// Whether a language has native speakers or is a prestige court/church/learned language.
public enum LanguageKind: String, Hashable, Sendable, Codable {
    case spoken
    case prestige
}

/// Struct-of-arrays table of all languages in the world (from `data/map/languages.txt`).
public struct LanguageTable: Sendable {
    public private(set) var key: [String] = []
    public private(set) var name: [String] = []
    /// Language family (used for "same language family" bonuses and display).
    public private(set) var family: [String] = []
    public private(set) var kind: [LanguageKind] = []
    private var indexByKey: [String: LanguageID] = [:]

    public init() {}

    public var count: Int { key.count }
    public var ids: [LanguageID] { (0..<count).map(LanguageID.init) }

    @discardableResult
    public mutating func add(key: String, name: String, family: String, kind: LanguageKind) -> LanguageID {
        let id = LanguageID(count)
        self.key.append(key)
        self.name.append(name)
        self.family.append(family)
        self.kind.append(kind)
        indexByKey[key] = id
        return id
    }

    public func id(forKey key: String) -> LanguageID? { indexByKey[key] }

    @inline(__always)
    public func isPrestige(_ id: LanguageID) -> Bool {
        id.index >= 0 && id.index < kind.count && kind[id.index] == .prestige
    }

    @inline(__always)
    public func isSpoken(_ id: LanguageID) -> Bool {
        id.index >= 0 && id.index < kind.count && kind[id.index] == .spoken
    }

    /// All distinct language family names, in first-seen order.
    public var families: [String] {
        var seen = Set<String>()
        return family.filter { seen.insert($0).inserted }
    }
}
