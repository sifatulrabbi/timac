import Foundation

public struct FocusMusicSettings: Codable, Sendable, Hashable {
  public var track: URL?
  public var playsDuringFocus: Bool

  public init(track: URL? = nil, playsDuringFocus: Bool = true) {
    self.track = track
    self.playsDuringFocus = playsDuringFocus
  }

  public init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    let defaults = FocusMusicSettings()
    track = try container.decodeIfPresent(URL.self, forKey: .track)
    playsDuringFocus = try container.decodeIfPresent(Bool.self, forKey: .playsDuringFocus) ?? defaults.playsDuringFocus
  }
}

public struct FocusMusic: Sendable, Hashable {
  public let track: URL
  public let isSilenced: Bool
  public let isAudible: Bool

  public init(track: URL, isSilenced: Bool, isAudible: Bool) {
    self.track = track
    self.isSilenced = isSilenced
    self.isAudible = isAudible
  }

  public static func during(_ snapshot: SessionSnapshot?, settings: FocusMusicSettings, isSilenced: Bool) -> FocusMusic? {
    guard settings.playsDuringFocus, let track = settings.track,
      let snapshot, snapshot.countdown?.block.kind == .focus
    else { return nil }
    return FocusMusic(track: track, isSilenced: isSilenced, isAudible: !isSilenced && snapshot.status == .running)
  }
}
