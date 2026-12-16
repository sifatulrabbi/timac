import Foundation

public struct MenuBarSettings: Codable, Sendable, Hashable {
  public var showsSeconds: Bool
  public var showsBlockName: Bool

  public init(showsSeconds: Bool = true, showsBlockName: Bool = false) {
    self.showsSeconds = showsSeconds
    self.showsBlockName = showsBlockName
  }

  public init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    let defaults = MenuBarSettings()
    showsSeconds = try container.decodeIfPresent(Bool.self, forKey: .showsSeconds) ?? defaults.showsSeconds
    showsBlockName = try container.decodeIfPresent(Bool.self, forKey: .showsBlockName) ?? defaults.showsBlockName
  }
}

public struct MenuBarContent: Sendable, Hashable {
  public enum Activity: Sendable, Hashable {
    case idle
    case running
    case paused
    case awaitingUser
  }

  public let symbolName: String
  public let text: String?
  public let activity: Activity
  public let progress: Double?
  public let blockKind: BlockKind?

  public static let progressSteps = 60

  public var isDimmed: Bool { activity == .paused || activity == .awaitingUser }

  public init(symbolName: String, text: String?, activity: Activity, progress: Double? = nil, blockKind: BlockKind? = nil) {
    self.symbolName = symbolName
    self.text = text
    self.activity = activity
    self.progress = progress
    self.blockKind = blockKind
  }

  public static let idle = MenuBarContent(symbolName: "timer", text: nil, activity: .idle)

  public init(snapshot: SessionSnapshot?, settings: MenuBarSettings) {
    guard let snapshot, snapshot.status != .finished else {
      self = .idle
      return
    }
    let time = DurationFormat.clock(snapshot.clock, showingSeconds: settings.showsSeconds)
    switch snapshot.mode {
    case .stopwatch:
      symbolName = "stopwatch"
      text = time
      progress = nil
      blockKind = nil
    case .countdown(let countdown):
      symbolName = Self.symbolName(for: countdown.block.kind)
      text = settings.showsBlockName ? "\(countdown.block.name) \(time)" : time
      progress = Self.quantized(countdown.progress)
      blockKind = countdown.block.kind
    }
    activity = Self.activity(for: snapshot.status)
  }

  private static func activity(for status: SessionStatus) -> Activity {
    switch status {
    case .running: .running
    case .paused: .paused
    case .awaitingUser: .awaitingUser
    case .finished: .idle
    }
  }

  private static func quantized(_ progress: Double) -> Double {
    let steps = Double(progressSteps)
    return (min(max(progress, 0), 1) * steps).rounded(.down) / steps
  }
}

extension MenuBarContent {
  static func symbolName(for kind: BlockKind) -> String {
    switch kind {
    case .focus: "brain.head.profile"
    case .rest: "cup.and.saucer"
    case .timer: "timer"
    }
  }
}
