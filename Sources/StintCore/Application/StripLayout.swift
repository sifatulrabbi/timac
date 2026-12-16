import Foundation

public enum StripLayout {
  public static func widths(for durations: [TimeInterval], in width: Double, spacing: Double, minimum: Double) -> [Double] {
    guard !durations.isEmpty else { return [] }
    let available = max(0, width - spacing * Double(durations.count - 1))
    let total = durations.reduce(0) { $0 + max($1, 0) }
    let equal = Array(repeating: available / Double(durations.count), count: durations.count)
    guard total > 0, minimum * Double(durations.count) < available else { return equal }

    var pinned = Set<Int>()
    while true {
      let free = available - minimum * Double(pinned.count)
      let freeTotal = durations.indices.filter { !pinned.contains($0) }.reduce(0) { $0 + max(durations[$1], 0) }
      let widths = durations.indices.map { index in
        pinned.contains(index) ? minimum : freeTotal > 0 ? free * max(durations[index], 0) / freeTotal : 0
      }
      let tooNarrow = durations.indices.filter { !pinned.contains($0) && widths[$0] < minimum }
      if tooNarrow.isEmpty { return widths }
      pinned.formUnion(tooNarrow)
    }
  }
}
