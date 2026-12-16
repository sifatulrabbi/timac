import Foundation

public struct Session: Codable, Sendable, Hashable, Identifiable {
  public enum Plan: Sendable, Hashable {
    case stopwatch
    case routine(Routine)
  }

  public static let awayThreshold: TimeInterval = 60
  static let stopwatchTitle = "Stopwatch"

  public let id: UUID
  public private(set) var isFinished = false
  private var lastAdvancedAt: Date
  private var mode: Mode

  private init(id: UUID, mode: Mode, at instant: Date) {
    self.id = id
    self.mode = mode
    self.lastAdvancedAt = instant
  }

  public static func start(_ plan: Plan, at instant: Date, id: UUID = UUID()) -> Session? {
    switch plan {
    case .stopwatch:
      return Session(id: id, mode: .stopwatch(StopwatchProgress(startingAt: instant)), at: instant)
    case .routine(let routine):
      guard routine.isRunnable else { return nil }
      return Session(id: id, mode: .sequence(RoutineProgress(routine: routine, startingAt: instant)), at: instant)
    }
  }

  public var plan: Plan {
    switch mode {
    case .stopwatch: .stopwatch
    case .sequence(let progress): .routine(progress.routine)
    }
  }

  public var title: String {
    switch mode {
    case .stopwatch: Self.stopwatchTitle
    case .sequence(let progress): progress.routine.name
    }
  }

  public mutating func advance(to instant: Date) -> [SessionEvent] {
    defer { lastAdvancedAt = instant }
    guard !isFinished, case .sequence(var progress) = mode else { return [] }
    let returnsFromAway = instant.timeIntervalSince(lastAdvancedAt) > Self.awayThreshold
    var events: [SessionEvent] = []
    while let end = progress.completionInstant(by: instant) {
      events.append(.blockEnded(progress.endedRun(sessionID: id, endedAt: end, outcome: .completed)!))
      guard progress.moveToNextBlock() else {
        events.append(finish(completed: true))
        break
      }
      if progress.routine.autoAdvance {
        progress.run = ActiveTime(startingAt: end)
        if returnsFromAway, progress.remaining(at: instant) <= 0 {
          progress.run = nil
        }
      }
    }
    if !isFinished { mode = .sequence(progress) }
    return events
  }

  public mutating func pause(at instant: Date) -> [SessionEvent] {
    perform(at: instant) { session in
      session.updateActiveTime { $0.pause(at: instant) }
      return []
    }
  }

  public mutating func resume(at instant: Date) -> [SessionEvent] {
    perform(at: instant) { session in
      switch session.mode {
      case .stopwatch(var progress):
        progress.run.resume(at: instant)
        session.mode = .stopwatch(progress)
      case .sequence(var progress):
        if progress.run == nil {
          progress.run = ActiveTime(startingAt: instant)
        } else {
          progress.run?.resume(at: instant)
        }
        session.mode = .sequence(progress)
      }
      return []
    }
  }

  public mutating func toggle(at instant: Date) -> [SessionEvent] {
    var events = advance(to: instant)
    switch snapshot(at: instant).status {
    case .running: events += pause(at: instant)
    case .paused, .awaitingUser: events += resume(at: instant)
    case .finished: break
    }
    return events
  }

  public mutating func skip(at instant: Date) -> [SessionEvent] {
    perform(at: instant) { session in
      guard case .sequence(var progress) = session.mode else { return [] }
      var events: [SessionEvent] = []
      if let run = progress.endedRun(sessionID: session.id, endedAt: instant, outcome: .skipped) {
        events.append(.blockEnded(run))
      }
      let wasRunning = progress.run?.isRunning == true
      guard progress.moveToNextBlock() else {
        events.append(session.finish(completed: false))
        return events
      }
      if wasRunning { progress.run = ActiveTime(startingAt: instant) }
      session.mode = .sequence(progress)
      return events
    }
  }

  public mutating func stop(at instant: Date) -> [SessionEvent] {
    perform(at: instant) { session in
      var events: [SessionEvent] = []
      switch session.mode {
      case .stopwatch(let progress):
        events.append(.blockEnded(progress.endedRun(sessionID: session.id, endedAt: instant)))
      case .sequence(let progress):
        if let run = progress.endedRun(sessionID: session.id, endedAt: instant, outcome: .stopped) {
          events.append(.blockEnded(run))
        }
      }
      events.append(session.finish(completed: false))
      return events
    }
  }

  public mutating func addTime(_ delta: TimeInterval, at instant: Date) -> [SessionEvent] {
    perform(at: instant) { session in
      guard case .sequence(var progress) = session.mode, let run = progress.run else { return [] }
      let floorKeepingRemainingAtZero = run.active(at: instant) - progress.block.duration
      let ceilingKeepingTheBlockWithinTheMaximum = Block.maximumDuration - progress.block.duration
      progress.addedTime = min(
        max(progress.addedTime + delta, floorKeepingRemainingAtZero), ceilingKeepingTheBlockWithinTheMaximum)
      session.mode = .sequence(progress)
      return []
    }
  }

  public mutating func lap(at instant: Date) -> [SessionEvent] {
    perform(at: instant) { session in
      guard case .stopwatch(var progress) = session.mode, progress.run.isRunning else { return [] }
      progress.laps.append(max(progress.run.active(at: instant), progress.laps.last ?? 0))
      session.mode = .stopwatch(progress)
      return []
    }
  }

  public func activeIntervals(at instant: Date) -> [DateInterval] {
    switch mode {
    case .stopwatch(let progress): progress.run.intervals(closingAt: instant)
    case .sequence(let progress): progress.run?.intervals(closingAt: instant) ?? []
    }
  }

  public func snapshot(at instant: Date) -> SessionSnapshot {
    switch mode {
    case .stopwatch(let progress):
      let status: SessionStatus = isFinished ? .finished : progress.run.isRunning ? .running : .paused
      return SessionSnapshot(
        sessionID: id, title: title, status: status,
        elapsed: progress.run.active(at: instant), mode: .stopwatch(laps: progress.lapList))
    case .sequence(let progress):
      let status: SessionStatus =
        if isFinished { .finished }
        else if let run = progress.run { run.isRunning ? .running : .paused }
        else { .awaitingUser }
      return SessionSnapshot(
        sessionID: id, title: title, status: status,
        elapsed: progress.elapsed(at: instant), mode: .countdown(progress.countdown(at: instant)))
    }
  }

  private mutating func perform(at instant: Date, _ command: (inout Session) -> [SessionEvent]) -> [SessionEvent] {
    var events = advance(to: instant)
    guard !isFinished else { return events }
    events += command(&self)
    events += advance(to: instant)
    return events
  }

  private mutating func updateActiveTime(_ update: (inout ActiveTime) -> Void) {
    switch mode {
    case .stopwatch(var progress):
      update(&progress.run)
      mode = .stopwatch(progress)
    case .sequence(var progress):
      guard var run = progress.run else { return }
      update(&run)
      progress.run = run
      mode = .sequence(progress)
    }
  }

  private mutating func finish(completed: Bool) -> SessionEvent {
    isFinished = true
    return .finished(completed: completed)
  }

  private enum CodingKeys: String, CodingKey {
    case id, isFinished, lastAdvancedAt, stopwatch, sequence
  }

  public init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    id = try container.decode(UUID.self, forKey: .id)
    isFinished = try container.decode(Bool.self, forKey: .isFinished)
    lastAdvancedAt = try container.decode(Date.self, forKey: .lastAdvancedAt)
    if let stopwatch = try container.decodeIfPresent(StopwatchProgress.self, forKey: .stopwatch) {
      mode = .stopwatch(stopwatch)
    } else {
      let sequence = try container.decode(RoutineProgress.self, forKey: .sequence)
      guard sequence.isValid else {
        throw DecodingError.dataCorruptedError(
          forKey: .sequence, in: container, debugDescription: "The routine cannot run from this position")
      }
      mode = .sequence(sequence)
    }
  }

  public func encode(to encoder: any Encoder) throws {
    var container = encoder.container(keyedBy: CodingKeys.self)
    try container.encode(id, forKey: .id)
    try container.encode(isFinished, forKey: .isFinished)
    try container.encode(lastAdvancedAt, forKey: .lastAdvancedAt)
    switch mode {
    case .stopwatch(let progress): try container.encode(progress, forKey: .stopwatch)
    case .sequence(let progress): try container.encode(progress, forKey: .sequence)
    }
  }
}

extension Session {
  enum Mode: Sendable, Hashable {
    case stopwatch(StopwatchProgress)
    case sequence(RoutineProgress)
  }

  struct ActiveTime: Codable, Sendable, Hashable {
    let startedAt: Date
    private var closedIntervals: [CodableInterval] = []
    private(set) var runningSince: Date?

    private enum CodingKeys: String, CodingKey {
      case startedAt, closedIntervals, runningSince
    }

    init(startingAt instant: Date) {
      startedAt = instant
      runningSince = instant
    }

    var isRunning: Bool { runningSince != nil }

    var activeBeforeRunning: TimeInterval {
      closedIntervals.reduce(0) { $0 + $1.interval.duration }
    }

    func active(at instant: Date) -> TimeInterval {
      intervals(closingAt: instant).reduce(0) { $0 + $1.duration }
    }

    func intervals(closingAt instant: Date) -> [DateInterval] {
      var intervals = closedIntervals.map(\.interval)
      if let runningSince, instant > runningSince {
        intervals.append(DateInterval(start: runningSince, end: instant))
      }
      return intervals
    }

    func endStamp(_ instant: Date) -> Date {
      max(instant, startedAt)
    }

    mutating func pause(at instant: Date) {
      guard let runningSince else { return }
      if instant > runningSince {
        closedIntervals.append(CodableInterval(DateInterval(start: runningSince, end: instant)))
      }
      self.runningSince = nil
    }

    mutating func resume(at instant: Date) {
      guard !isRunning else { return }
      runningSince = instant
    }
  }

  struct StopwatchProgress: Codable, Sendable, Hashable {
    var run: ActiveTime
    var laps: [TimeInterval] = []

    private enum CodingKeys: String, CodingKey {
      case run, laps
    }

    init(startingAt instant: Date) {
      run = ActiveTime(startingAt: instant)
    }

    var lapList: [Lap] {
      laps.enumerated().map { index, total in
        Lap(number: index + 1, split: total - (index > 0 ? laps[index - 1] : 0), total: total)
      }
    }

    func endedRun(sessionID: UUID, endedAt instant: Date) -> BlockRun {
      BlockRun(
        sessionID: sessionID, blockName: Session.stopwatchTitle, kind: .stopwatch,
        start: run.startedAt, end: run.endStamp(instant), activeIntervals: run.intervals(closingAt: instant),
        outcome: .stopped)
    }
  }

  struct RoutineProgress: Codable, Sendable, Hashable {
    let routine: Routine
    var blockIndex = 0
    var cycleIndex = 0
    var addedTime: TimeInterval = 0
    var run: ActiveTime?

    private enum CodingKeys: String, CodingKey {
      case routine, blockIndex, cycleIndex, addedTime, run
    }

    var isValid: Bool {
      routine.isRunnable
        && routine.blocks.indices.contains(blockIndex)
        && cycleIndex >= 0
        && cycleIndex < (routine.repetition.cycleCount ?? Int.max)
        && addedTime.isFinite
    }

    init(routine: Routine, startingAt instant: Date) {
      self.routine = routine
      run = ActiveTime(startingAt: instant)
    }

    var block: Block { routine.blocks[blockIndex] }

    var allotted: TimeInterval { max(0, block.duration + addedTime) }

    func elapsed(at instant: Date) -> TimeInterval {
      min(allotted, run?.active(at: instant) ?? 0)
    }

    func remaining(at instant: Date) -> TimeInterval {
      allotted - elapsed(at: instant)
    }

    var endsAt: Date? {
      guard let run, let runningSince = run.runningSince else { return nil }
      return runningSince + (allotted - run.activeBeforeRunning)
    }

    func completionInstant(by instant: Date) -> Date? {
      guard let endsAt, remaining(at: instant) <= 0 else { return nil }
      return min(endsAt, instant)
    }

    var nextPosition: (blockIndex: Int, cycleIndex: Int)? {
      if blockIndex + 1 < routine.blocks.count { return (blockIndex + 1, cycleIndex) }
      if let cycleCount = routine.repetition.cycleCount, cycleIndex + 1 >= cycleCount { return nil }
      return (0, cycleIndex + 1)
    }

    mutating func moveToNextBlock() -> Bool {
      guard let next = nextPosition else { return false }
      blockIndex = next.blockIndex
      cycleIndex = next.cycleIndex
      addedTime = 0
      run = nil
      return true
    }

    func endedRun(sessionID: UUID, endedAt instant: Date, outcome: BlockOutcome) -> BlockRun? {
      guard let run else { return nil }
      return BlockRun(
        sessionID: sessionID, routineID: routine.id, routineName: routine.name, blockID: block.id,
        blockName: block.name, blockIndex: blockIndex, cycleIndex: cycleIndex, kind: EntryKind(block.kind),
        plannedDuration: block.duration, start: run.startedAt, end: run.endStamp(instant),
        activeIntervals: run.intervals(closingAt: instant), outcome: outcome)
    }

    func countdown(at instant: Date) -> SessionSnapshot.Countdown {
      let elapsed = elapsed(at: instant)
      return SessionSnapshot.Countdown(
        block: block,
        blocks: routine.blocks,
        remaining: allotted - elapsed,
        progress: allotted > 0 ? elapsed / allotted : 1,
        endsAt: endsAt,
        position: RoutinePosition(
          blockIndex: blockIndex, blockCount: routine.blocks.count,
          cycleIndex: cycleIndex, cycleCount: routine.repetition.cycleCount),
        next: nextPosition.map { routine.blocks[$0.blockIndex] },
        nextStartsAutomatically: routine.autoAdvance)
    }
  }
}
