import Foundation

public struct RoutineDraft: Sendable, Hashable {
  public enum FieldProblem: Sendable, Hashable {
    case empty
    case tooLong
    case unreadableDuration
  }

  public private(set) var routine: Routine
  public private(set) var name: String
  private var blockNames: [Block.ID: String]
  private var durations: [Block.ID: String]

  public init(_ routine: Routine) {
    self.routine = routine
    name = routine.name
    blockNames = [:]
    durations = [:]
    for block in routine.blocks { showFields(of: block) }
  }

  public var nameProblem: FieldProblem? {
    let trimmed = Self.trimmed(name)
    if trimmed.isEmpty { return .empty }
    return trimmed.count > Routine.maximumNameLength ? .tooLong : nil
  }

  public func blockName(_ id: Block.ID) -> String { blockNames[id] ?? "" }

  public func blockNameProblem(_ id: Block.ID) -> FieldProblem? {
    Self.trimmed(blockName(id)).count > Routine.maximumNameLength ? .tooLong : nil
  }

  public func duration(_ id: Block.ID) -> String { durations[id] ?? "" }

  public func durationProblem(_ id: Block.ID) -> FieldProblem? {
    DurationFormat.parse(duration(id)) == nil ? .unreadableDuration : nil
  }

  public var canRemoveBlocks: Bool { routine.blocks.count > 1 }

  public var lengthSummary: String {
    let round = DurationFormat.compact(routine.cycleDuration)
    switch routine.repetition {
    case .once: return round
    case .times(let count):
      return "\(count) rounds of \(round), \(DurationFormat.compact(routine.cycleDuration * Double(count))) in all"
    case .forever: return "\(round) a round, repeats until you stop"
    }
  }

  public mutating func setName(_ text: String) {
    name = text
    guard nameProblem == nil else { return }
    routine.name = Self.trimmed(text)
  }

  public mutating func setBlockName(_ text: String, forBlock id: Block.ID) {
    guard let index = index(of: id) else { return }
    blockNames[id] = text
    guard blockNameProblem(id) == nil else { return }
    routine.blocks[index].name = storedBlockName(text, kind: routine.blocks[index].kind)
  }

  public mutating func setKind(_ kind: BlockKind, forBlock id: Block.ID) {
    guard let index = index(of: id) else { return }
    routine.blocks[index].kind = kind
    guard blockNameProblem(id) == nil else { return }
    routine.blocks[index].name = storedBlockName(blockName(id), kind: kind)
  }

  public mutating func setDuration(_ text: String, forBlock id: Block.ID) {
    guard let index = index(of: id) else { return }
    durations[id] = text
    guard let parsed = DurationFormat.parse(text) else { return }
    routine.blocks[index].duration = parsed
  }

  public mutating func tidyDuration(forBlock id: Block.ID) {
    guard durationProblem(id) == nil, let index = index(of: id) else { return }
    durations[id] = DurationFormat.compact(routine.blocks[index].duration)
  }

  public mutating func setRepetition(_ repetition: Routine.Repetition) {
    routine.repetition = repetition
  }

  public mutating func setAutoAdvance(_ autoAdvance: Bool) {
    routine.autoAdvance = autoAdvance
  }

  @discardableResult
  public mutating func addBlock() -> Block.ID {
    let kind: BlockKind = routine.blocks.last?.kind == .focus ? .rest : .focus
    let block = Block(name: Self.defaultName(for: kind), kind: kind, duration: kind == .focus ? 25 * 60 : 5 * 60)
    routine.blocks.append(block)
    showFields(of: block)
    return block.id
  }

  public mutating func removeBlock(id: Block.ID) {
    guard canRemoveBlocks else { return }
    routine.blocks.removeAll { $0.id == id }
    blockNames[id] = nil
    durations[id] = nil
  }

  public mutating func moveBlock(id: Block.ID, by offset: Int) {
    guard let index = index(of: id), routine.blocks.indices.contains(index + offset) else { return }
    routine.blocks.swapAt(index, index + offset)
  }

  public mutating func moveBlocks(fromOffsets source: IndexSet, toOffset destination: Int) {
    routine.blocks = routine.blocks.moving(fromOffsets: source, toOffset: destination)
  }

  public static func defaultName(for kind: BlockKind) -> String {
    switch kind {
    case .focus: "Focus"
    case .rest: "Break"
    case .timer: "Timer"
    }
  }

  private mutating func showFields(of block: Block) {
    blockNames[block.id] = block.name
    durations[block.id] = DurationFormat.compact(block.duration)
  }

  private func index(of id: Block.ID) -> Int? {
    routine.blocks.firstIndex { $0.id == id }
  }

  private func storedBlockName(_ text: String, kind: BlockKind) -> String {
    let trimmed = Self.trimmed(text)
    return trimmed.isEmpty ? Self.defaultName(for: kind) : trimmed
  }

  private static func trimmed(_ text: String) -> String {
    text.trimmingCharacters(in: .whitespacesAndNewlines)
  }
}
