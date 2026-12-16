import Foundation
import StintCore

enum StintURLCommand: Hashable {
  static let scheme = "stint"

  case timer(duration: TimeInterval, name: String?)
  case focusBlock(duration: TimeInterval, name: String?)
  case stopwatch
  case pomodoro
  case routine(name: String)
  case pause
  case resume
  case toggle
  case skip
  case stop
  case lap

  init?(url: URL) {
    guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
      components.scheme?.lowercased() == Self.scheme
    else { return nil }
    let host = components.host ?? ""
    let verb = (host.isEmpty ? components.path : host)
      .trimmingCharacters(in: CharacterSet(charactersIn: "/"))
      .lowercased()
    let query = Dictionary(
      (components.queryItems ?? []).map { ($0.name.lowercased(), $0.value ?? "") },
      uniquingKeysWith: { first, _ in first })
    let name = query["name"].flatMap { $0.isEmpty ? nil : $0 }
    let duration = query["duration"].flatMap(DurationFormat.parse)

    switch verb {
    case "timer":
      guard let duration else { return nil }
      self = .timer(duration: duration, name: name)
    case "focus":
      guard let duration else { return nil }
      self = .focusBlock(duration: duration, name: name)
    case "routine":
      guard let name else { return nil }
      self = .routine(name: name)
    case "stopwatch": self = .stopwatch
    case "pomodoro": self = .pomodoro
    case "pause": self = .pause
    case "resume": self = .resume
    case "toggle": self = .toggle
    case "skip": self = .skip
    case "stop": self = .stop
    case "lap": self = .lap
    default: return nil
    }
  }
}
