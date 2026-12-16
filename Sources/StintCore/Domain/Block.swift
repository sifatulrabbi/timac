import Foundation

public enum BlockKind: String, Codable, Sendable, Hashable, CaseIterable {
  case focus
  case rest
  case timer
}

public struct Block: Codable, Sendable, Hashable, Identifiable {
  public static let maximumDuration: TimeInterval = 999 * 86_400

  public var id: UUID
  public var name: String
  public var kind: BlockKind
  public var duration: TimeInterval

  public init(id: UUID = UUID(), name: String, kind: BlockKind, duration: TimeInterval) {
    self.id = id
    self.name = name
    self.kind = kind
    self.duration = duration
  }
}
