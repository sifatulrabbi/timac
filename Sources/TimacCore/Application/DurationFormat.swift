import Foundation

public enum DurationFormat {
  private static let minute = 60
  private static let hour = 3_600
  private static let day = 86_400

  public static func clock(_ reading: ClockReading, showingSeconds: Bool = true) -> String {
    let seconds = reading.seconds
    if seconds >= day {
      let hours = rounded(seconds, toWhole: hour, reading.direction)
      return "\(hours / 24)d \(hours % 24)h"
    }
    if showingSeconds {
      if seconds < hour {
        return String(format: "%02d:%02d", seconds / minute, seconds % minute)
      }
      return String(format: "%d:%02d:%02d", seconds / hour, seconds % hour / minute, seconds % minute)
    }
    let minutes = rounded(seconds, toWhole: minute, reading.direction)
    if minutes < 60 { return "\(minutes)m" }
    if minutes < 24 * 60 { return "\(minutes / 60)h \(minutes % 60)m" }
    return "\(minutes / (24 * 60))d \(minutes % (24 * 60) / 60)h"
  }

  public static func compact(_ duration: TimeInterval) -> String {
    let seconds = Int(saturating: duration.rounded())
    let parts = [
      (seconds / day, "d"),
      (seconds % day / hour, "h"),
      (seconds % hour / minute, "m"),
      (seconds % minute, "s"),
    ]
    let shown = parts.filter { $0.0 > 0 }.map { "\($0.0)\($0.1)" }
    return shown.isEmpty ? "0s" : shown.joined(separator: " ")
  }

  public static func parse(_ text: String) -> TimeInterval? {
    let input = text.trimmingCharacters(in: .whitespaces).lowercased()
    let total =
      if input.contains(":") { parseClock(input) }
      else if let minutes = number(input) { minutes * 60 }
      else { parseUnits(input) }
    guard let total, total.isFinite else { return nil }
    let whole = total.rounded()
    return (1...Block.maximumDuration).contains(whole) ? whole : nil
  }

  private static func rounded(_ seconds: Int, toWhole unit: Int, _ direction: ClockReading.Direction) -> Int {
    switch direction {
    case .down: (seconds + unit - 1) / unit
    case .up: seconds / unit
    }
  }

  private static func parseClock(_ input: String) -> TimeInterval? {
    let fields = input.split(separator: ":", omittingEmptySubsequences: false)
    guard (2...3).contains(fields.count) else { return nil }
    let values = fields.compactMap { field in
      field.allSatisfy(\.isASCII) && field.allSatisfy(\.isNumber) && !field.isEmpty ? Int(field) : nil
    }
    guard values.count == fields.count, values.dropFirst().allSatisfy({ $0 < 60 }) else { return nil }
    return TimeInterval(values.reduce(0) { $0 * 60 + $1 })
  }

  private static func parseUnits(_ input: String) -> TimeInterval? {
    let unitSeconds: [Character: TimeInterval] = ["d": 86_400, "h": 3_600, "m": 60, "s": 1]
    let order: [Character] = ["d", "h", "m", "s"]
    var remaining = Substring(input)
    var total: TimeInterval = 0
    var lastUnitIndex = -1
    while !remaining.isEmpty {
      let digits = remaining.prefix { $0.isNumber || $0 == "." }
      guard let value = number(String(digits)) else { return nil }
      remaining = remaining.dropFirst(digits.count).drop { $0 == " " }
      guard let unit = remaining.first, let unitIndex = order.firstIndex(of: unit), unitIndex > lastUnitIndex else {
        return nil
      }
      total += value * unitSeconds[unit]!
      lastUnitIndex = unitIndex
      remaining = remaining.dropFirst().drop { $0 == " " }
    }
    return lastUnitIndex >= 0 ? total : nil
  }

  private static func number(_ text: String) -> Double? {
    guard !text.isEmpty, text.allSatisfy({ $0.isASCII && ($0.isNumber || $0 == ".") }) else { return nil }
    return Double(text)
  }
}
