import Foundation

public enum SessionStatus: Sendable, Hashable {
  case running
  case paused
  case awaitingUser
  case finished
}

public struct ClockReading: Sendable, Hashable {
  public enum Direction: Sendable, Hashable {
    case down
    case up
  }

  public let seconds: Int
  public let direction: Direction

  public init(seconds: Int, direction: Direction) {
    self.seconds = seconds
    self.direction = direction
  }

  public init(_ duration: TimeInterval, direction: Direction) {
    let rounded = direction == .down ? duration.rounded(.up) : duration.rounded(.down)
    self.init(seconds: Int(saturating: rounded), direction: direction)
  }
}

public struct RoutinePosition: Sendable, Hashable {
  public let blockIndex: Int
  public let blockCount: Int
  public let cycleIndex: Int
  public let cycleCount: Int?

  public init(blockIndex: Int, blockCount: Int, cycleIndex: Int, cycleCount: Int?) {
    self.blockIndex = blockIndex
    self.blockCount = blockCount
    self.cycleIndex = cycleIndex
    self.cycleCount = cycleCount
  }

  public var isSingleRun: Bool { blockCount == 1 && cycleCount == 1 }
}

public struct Lap: Sendable, Hashable {
  public let number: Int
  public let split: TimeInterval
  public let total: TimeInterval

  public init(number: Int, split: TimeInterval, total: TimeInterval) {
    self.number = number
    self.split = split
    self.total = total
  }
}

public struct SessionSnapshot: Sendable, Hashable {
  public struct Countdown: Sendable, Hashable {
    public let block: Block
    public let blocks: [Block]
    public let remaining: TimeInterval
    public let progress: Double
    public let endsAt: Date?
    public let position: RoutinePosition
    public let next: Block?
    public let nextStartsAutomatically: Bool
  }

  public enum Mode: Sendable, Hashable {
    case stopwatch(laps: [Lap])
    case countdown(Countdown)
  }

  public let sessionID: UUID
  public let title: String
  public let status: SessionStatus
  public let elapsed: TimeInterval
  public let mode: Mode

  public var countdown: Countdown? {
    if case .countdown(let countdown) = mode { return countdown }
    return nil
  }

  public var clock: ClockReading {
    switch mode {
    case .stopwatch: ClockReading(elapsed, direction: .up)
    case .countdown(let countdown): ClockReading(countdown.remaining, direction: .down)
    }
  }

  public var timeUntilClockChanges: TimeInterval? {
    guard status == .running else { return nil }
    let shown = countdown?.remaining ?? elapsed
    let fraction = shown - shown.rounded(.down)
    switch mode {
    case .countdown: return fraction == 0 ? 1 : fraction
    case .stopwatch: return 1 - fraction
    }
  }
}
