import Foundation

extension Int {
  static let saturatedSeconds = 1_000_000_000_000_000

  init(saturating seconds: Double) {
    guard !seconds.isNaN else {
      self = 0
      return
    }
    self = Int(Swift.min(Swift.max(seconds, 0), Double(Self.saturatedSeconds)))
  }
}
