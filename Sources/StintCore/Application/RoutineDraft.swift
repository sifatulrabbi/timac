import Foundation

public struct RoutineDraft: Sendable, Hashable {
  public enum Problem: Sendable, Hashable {
    case unnamed
    case noBlocks
  }

  public let original: Routine
  public var routine: Routine

  public init(_ routine: Routine) {
    original = routine
    self.routine = routine
  }

  public var hasChanges: Bool { saved != original }

  public var problem: Problem? {
    if routine.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return .unnamed }
    if routine.blocks.isEmpty { return .noBlocks }
    return nil
  }

  public var canSave: Bool { problem == nil && saved.isRunnable }

  public var saved: Routine {
    var saved = routine
    saved.name = routine.name.trimmingCharacters(in: .whitespacesAndNewlines)
    saved.blocks = routine.blocks.map { block in
      var block = block
      let name = block.name.trimmingCharacters(in: .whitespacesAndNewlines)
      block.name = name.isEmpty ? Self.defaultName(for: block.kind) : name
      return block
    }
    return saved
  }

  public var lengthSummary: String {
    let round = DurationFormat.compact(routine.cycleDuration)
    switch routine.repetition {
    case .once: return round
    case .times(let count):
      return "\(count) rounds of \(round), \(DurationFormat.compact(routine.cycleDuration * Double(count))) in all"
    case .forever: return "\(round) a round, repeats until you stop"
    }
  }

  @discardableResult
  public mutating func addBlock() -> Block.ID {
    let kind: BlockKind = routine.blocks.last?.kind == .focus ? .rest : .focus
    let block = Block(name: Self.defaultName(for: kind), kind: kind, duration: kind == .focus ? 25 * 60 : 5 * 60)
    routine.blocks.append(block)
    return block.id
  }

  public mutating func removeBlock(id: Block.ID) {
    routine.blocks.removeAll { $0.id == id }
  }

  public mutating func moveBlock(id: Block.ID, by offset: Int) {
    guard let index = routine.blocks.firstIndex(where: { $0.id == id }),
      routine.blocks.indices.contains(index + offset)
    else { return }
    routine.blocks.swapAt(index, index + offset)
  }

  public mutating func moveBlocks(fromOffsets source: IndexSet, toOffset destination: Int) {
    routine.blocks = routine.blocks.moving(fromOffsets: source, toOffset: destination)
  }

  @discardableResult
  public mutating func setDuration(_ text: String, forBlock id: Block.ID) -> Bool {
    guard let duration = DurationFormat.parse(text),
      let index = routine.blocks.firstIndex(where: { $0.id == id })
    else { return false }
    routine.blocks[index].duration = duration
    return true
  }

  public mutating func revert() {
    routine = original
  }

  public static func defaultName(for kind: BlockKind) -> String {
    switch kind {
    case .focus: "Focus"
    case .rest: "Break"
    case .timer: "Timer"
    }
  }
}
