import Foundation

public struct Routine: Codable, Sendable, Hashable, Identifiable {
  public enum Repetition: Codable, Sendable, Hashable {
    case once
    case times(Int)
    case forever

    public var cycleCount: Int? {
      switch self {
      case .once: 1
      case .times(let count): count
      case .forever: nil
      }
    }
  }

  public var id: UUID
  public var name: String
  public var blocks: [Block]
  public var repetition: Repetition
  public var autoAdvance: Bool

  public init(
    id: UUID = UUID(),
    name: String,
    blocks: [Block],
    repetition: Repetition = .once,
    autoAdvance: Bool = true
  ) {
    self.id = id
    self.name = name
    self.blocks = blocks
    self.repetition = repetition
    self.autoAdvance = autoAdvance
  }

  public var cycleDuration: TimeInterval {
    blocks.reduce(0) { $0 + $1.duration }
  }

  public var totalDuration: TimeInterval? {
    repetition.cycleCount.map { cycleDuration * Double($0) }
  }

  public var isRunnable: Bool {
    !blocks.isEmpty
      && blocks.allSatisfy { (0...Block.maximumDuration).contains($0.duration) }
      && cycleDuration > 0
      && (repetition.cycleCount ?? 1) >= 1
  }
}

extension Routine {
  public static func timer(duration: TimeInterval, name: String = "Timer", kind: BlockKind = .timer) -> Routine {
    Routine(name: name, blocks: [Block(name: name, kind: kind, duration: duration)])
  }

  public static func focusBlock(duration: TimeInterval, name: String = "Focus") -> Routine {
    timer(duration: duration, name: name, kind: .focus)
  }

  public static func pomodoro(_ config: PomodoroConfig, name: String = "Pomodoro") -> Routine {
    let rounds = min(max(1, config.roundsBeforeLongBreak), PomodoroConfig.maximumRounds)
    let blocks = (1...rounds).flatMap { round in
      [
        Block(name: "Focus", kind: .focus, duration: config.focus),
        round == rounds
          ? Block(name: "Long Break", kind: .rest, duration: config.longBreak)
          : Block(name: "Short Break", kind: .rest, duration: config.shortBreak),
      ]
    }
    return Routine(name: name, blocks: blocks, repetition: .forever, autoAdvance: true)
  }

  public static func deepWorkDay() -> Routine {
    Routine(
      name: "Deep Work Day",
      blocks: [
        Block(name: "Deep Work", kind: .focus, duration: 2 * 3_600),
        Block(name: "Break", kind: .rest, duration: 20 * 60),
        Block(name: "Deep Work", kind: .focus, duration: 2 * 3_600),
        Block(name: "Long Break", kind: .rest, duration: 3_600),
        Block(name: "Deep Work", kind: .focus, duration: 2 * 3_600),
      ],
      repetition: .once,
      autoAdvance: true
    )
  }
}
