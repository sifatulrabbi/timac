import Foundation
import StintCore

let t0 = Date(timeIntervalSinceReferenceDate: 800_000_000)

func block(_ name: String, _ kind: BlockKind, _ duration: TimeInterval) -> Block {
  Block(name: name, kind: kind, duration: duration)
}

func block(_ name: String, _ duration: TimeInterval) -> Block {
  block(name, .focus, duration)
}

func routine(
  _ blocks: [Block],
  repetition: Routine.Repetition = .once,
  autoAdvance: Bool = true,
  name: String = "Day"
) -> Routine {
  Routine(name: name, blocks: blocks, repetition: repetition, autoAdvance: autoAdvance)
}

func started(_ routine: Routine, at instant: Date = t0) -> Session {
  Session.start(.routine(routine), at: instant)!
}

func startedStopwatch(at instant: Date = t0) -> Session {
  Session.start(.stopwatch, at: instant)!
}

func relaunched(_ session: Session) throws -> Session {
  let data = try JSONEncoder().encode(session)
  return try JSONDecoder().decode(Session.self, from: data)
}

extension Session {
  func countdown(at instant: Date) -> SessionSnapshot.Countdown? {
    if case .countdown(let countdown) = snapshot(at: instant).mode { return countdown }
    return nil
  }

  func laps(at instant: Date) -> [Lap] {
    if case .stopwatch(let laps) = snapshot(at: instant).mode { return laps }
    return []
  }

  func status(at instant: Date) -> SessionStatus {
    snapshot(at: instant).status
  }
}

extension Array where Element == SessionEvent {
  var entries: [TimeEntry] {
    compactMap { event in
      if case .blockEnded(let entry) = event { return entry }
      return nil
    }
  }
}
