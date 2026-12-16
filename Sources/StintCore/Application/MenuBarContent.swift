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
  public let symbolName: String
  public let text: String?
  public let isDimmed: Bool
  public let progress: Double?
  public let blockKind: BlockKind?

  public static let progressSteps = 60

  public init(symbolName: String, text: String?, isDimmed: Bool, progress: Double? = nil, blockKind: BlockKind? = nil) {
    self.symbolName = symbolName
    self.text = text
    self.isDimmed = isDimmed
    self.progress = progress
    self.blockKind = blockKind
  }

  public static let idle = MenuBarContent(symbolName: "timer", text: nil, isDimmed: false)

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
    isDimmed = snapshot.status != .running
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
