import Foundation

extension Array {
  func moving(fromOffsets source: IndexSet, toOffset destination: Int) -> [Element] {
    let moving = source.map { self[$0] }
    let insertionIndex = destination - source.count(in: 0..<destination)
    var remaining = enumerated().filter { !source.contains($0.offset) }.map(\.element)
    remaining.insert(contentsOf: moving, at: insertionIndex)
    return remaining
  }
}
