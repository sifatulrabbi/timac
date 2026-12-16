import Foundation

public enum EntryKind: String, Codable, Sendable, Hashable {
  case focus
  case rest
  case timer
  case stopwatch

  init(_ kind: BlockKind) {
    switch kind {
    case .focus: self = .focus
    case .rest: self = .rest
    case .timer: self = .timer
    }
  }
}

public enum BlockOutcome: String, Codable, Sendable, Hashable {
  case completed
  case skipped
  case stopped
}

public struct BlockRun: Codable, Sendable, Hashable {
  public var sessionID: UUID
  public var routineID: UUID?
  public var routineName: String?
  public var blockID: UUID?
  public var blockName: String
  public var blockIndex: Int
  public var cycleIndex: Int
  public var kind: EntryKind
  public var plannedDuration: TimeInterval?
  public var start: Date
  public var end: Date
  public var activeIntervals: [DateInterval]
  public var outcome: BlockOutcome

  public init(
    sessionID: UUID,
    routineID: UUID? = nil,
    routineName: String? = nil,
    blockID: UUID? = nil,
    blockName: String,
    blockIndex: Int = 0,
    cycleIndex: Int = 0,
    kind: EntryKind,
    plannedDuration: TimeInterval? = nil,
    start: Date,
    end: Date,
    activeIntervals: [DateInterval],
    outcome: BlockOutcome
  ) {
    self.sessionID = sessionID
    self.routineID = routineID
    self.routineName = routineName
    self.blockID = blockID
    self.blockName = blockName
    self.blockIndex = blockIndex
    self.cycleIndex = cycleIndex
    self.kind = kind
    self.plannedDuration = plannedDuration
    self.start = start
    self.end = end
    self.activeIntervals = activeIntervals
    self.outcome = outcome
  }

  public static func id(sessionID: UUID, cycleIndex: Int, blockIndex: Int) -> String {
    "\(sessionID.uuidString)-\(cycleIndex)-\(blockIndex)"
  }

  public var id: String {
    Self.id(sessionID: sessionID, cycleIndex: cycleIndex, blockIndex: blockIndex)
  }

  public var activeDuration: TimeInterval {
    activeIntervals.reduce(0) { $0 + $1.duration }
  }

  public var completed: Bool { outcome == .completed }

  private enum CodingKeys: String, CodingKey {
    case sessionID, routineID, routineName, blockID, blockName, blockIndex, cycleIndex, kind
    case plannedDuration, start, end, activeIntervals, outcome
  }

  public init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    sessionID = try container.decode(UUID.self, forKey: .sessionID)
    routineID = try container.decodeIfPresent(UUID.self, forKey: .routineID)
    routineName = try container.decodeIfPresent(String.self, forKey: .routineName)
    blockID = try container.decodeIfPresent(UUID.self, forKey: .blockID)
    blockName = try container.decode(String.self, forKey: .blockName)
    blockIndex = try container.decode(Int.self, forKey: .blockIndex)
    cycleIndex = try container.decode(Int.self, forKey: .cycleIndex)
    kind = try container.decode(EntryKind.self, forKey: .kind)
    plannedDuration = try container.decodeIfPresent(TimeInterval.self, forKey: .plannedDuration)
    start = try container.decode(Date.self, forKey: .start)
    end = try container.decode(Date.self, forKey: .end)
    activeIntervals = try container.decode([CodableInterval].self, forKey: .activeIntervals).map(\.interval)
    outcome = try container.decode(BlockOutcome.self, forKey: .outcome)
  }

  public func encode(to encoder: any Encoder) throws {
    var container = encoder.container(keyedBy: CodingKeys.self)
    try container.encode(sessionID, forKey: .sessionID)
    try container.encodeIfPresent(routineID, forKey: .routineID)
    try container.encodeIfPresent(routineName, forKey: .routineName)
    try container.encodeIfPresent(blockID, forKey: .blockID)
    try container.encode(blockName, forKey: .blockName)
    try container.encode(blockIndex, forKey: .blockIndex)
    try container.encode(cycleIndex, forKey: .cycleIndex)
    try container.encode(kind, forKey: .kind)
    try container.encodeIfPresent(plannedDuration, forKey: .plannedDuration)
    try container.encode(start, forKey: .start)
    try container.encode(end, forKey: .end)
    try container.encode(activeIntervals.map(CodableInterval.init), forKey: .activeIntervals)
    try container.encode(outcome, forKey: .outcome)
  }
}

@dynamicMemberLookup
public struct TimeEntry: Codable, Sendable, Hashable {
  public static let currentSchemaVersion = 1

  public var run: BlockRun
  public var utcOffsetSeconds: Int
  public var schemaVersion: Int

  public init(_ run: BlockRun, utcOffsetSeconds: Int) {
    self.run = run
    self.utcOffsetSeconds = utcOffsetSeconds
    schemaVersion = Self.currentSchemaVersion
  }

  public subscript<Value>(dynamicMember keyPath: KeyPath<BlockRun, Value>) -> Value {
    run[keyPath: keyPath]
  }

  private enum CodingKeys: String, CodingKey {
    case schema, id, activeDuration, utcOffsetSeconds
  }

  public init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    run = try BlockRun(from: decoder)
    utcOffsetSeconds = try container.decode(Int.self, forKey: .utcOffsetSeconds)
    schemaVersion = try container.decode(Int.self, forKey: .schema)
  }

  public func encode(to encoder: any Encoder) throws {
    try run.encode(to: encoder)
    var container = encoder.container(keyedBy: CodingKeys.self)
    try container.encode(schemaVersion, forKey: .schema)
    try container.encode(run.id, forKey: .id)
    try container.encode(run.activeDuration, forKey: .activeDuration)
    try container.encode(utcOffsetSeconds, forKey: .utcOffsetSeconds)
  }
}

public enum SessionEvent: Sendable, Hashable {
  case blockEnded(BlockRun)
  case finished(completed: Bool)
}

extension Array where Element == DateInterval {
  public func activeDuration(within window: DateInterval) -> TimeInterval {
    reduce(0) { total, interval in total + (interval.intersection(with: window)?.duration ?? 0) }
  }
}

struct CodableInterval: Codable, Hashable {
  let start: Date
  let end: Date

  init(_ interval: DateInterval) {
    start = interval.start
    end = interval.end
  }

  var interval: DateInterval { DateInterval(start: start, end: max(start, end)) }
}
