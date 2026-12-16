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

public struct TimeEntry: Codable, Sendable, Hashable {
  public var sessionID: UUID
  public var routineName: String?
  public var blockName: String
  public var kind: EntryKind
  public var start: Date
  public var end: Date
  public var activeDuration: TimeInterval
  public var outcome: BlockOutcome

  public init(
    sessionID: UUID,
    routineName: String?,
    blockName: String,
    kind: EntryKind,
    start: Date,
    end: Date,
    activeDuration: TimeInterval,
    outcome: BlockOutcome
  ) {
    self.sessionID = sessionID
    self.routineName = routineName
    self.blockName = blockName
    self.kind = kind
    self.start = start
    self.end = end
    self.activeDuration = activeDuration
    self.outcome = outcome
  }

  public var completed: Bool { outcome == .completed }
}

public enum SessionEvent: Sendable, Hashable {
  case blockEnded(TimeEntry)
  case finished(completed: Bool)
}
