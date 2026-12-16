import Foundation
import Testing
import StintCore

@Suite("Routine draft")
struct RoutineDraftTests {
  let deepWork = Routine.deepWorkDay()

  @Test func freshDraftShowsTheRoutineWithNoProblems() {
    let draft = RoutineDraft(deepWork)
    let first = deepWork.blocks[0]

    #expect(draft.routine == deepWork)
    #expect(draft.name == deepWork.name)
    #expect(draft.blockName(first.id) == first.name)
    #expect(draft.duration(first.id) == DurationFormat.compact(first.duration))
    #expect(draft.nameProblem == nil)
    #expect(draft.durationProblem(first.id) == nil)
  }

  @Test func aValidNameAppliesAtOnceTrimmedWhileTheFieldKeepsWhatWasTyped() {
    var draft = RoutineDraft(deepWork)

    draft.setName("  Morning ")

    #expect(draft.routine.name == "Morning")
    #expect(draft.name == "  Morning ")
  }

  @Test func anEmptyNameKeepsTheLastValidOneAndSaysWhy() {
    var draft = RoutineDraft(deepWork)
    draft.setName("Morning")

    draft.setName("   ")

    #expect(draft.routine.name == "Morning")
    #expect(draft.nameProblem == .empty)
  }

  @Test func aNameOverTheCapIsRefusedRatherThanCut() {
    var draft = RoutineDraft(deepWork)
    let longest = String(repeating: "a", count: Routine.maximumNameLength)

    draft.setName(longest + "b")
    #expect(draft.routine.name == deepWork.name)
    #expect(draft.nameProblem == .tooLong)

    draft.setName(longest)
    #expect(draft.routine.name == longest)
    #expect(draft.nameProblem == nil)
  }

  @Test func anEmptyBlockNameIsStoredAsItsKindAndALongOneIsRefused() {
    var draft = RoutineDraft(deepWork)
    let id = deepWork.blocks[1].id

    draft.setBlockName("", forBlock: id)
    #expect(draft.routine.blocks[1].name == "Break")
    #expect(draft.blockName(id) == "")
    #expect(draft.blockNameProblem(id) == nil)

    draft.setBlockName(String(repeating: "x", count: Routine.maximumNameLength + 1), forBlock: id)
    #expect(draft.routine.blocks[1].name == "Break")
    #expect(draft.blockNameProblem(id) == .tooLong)
  }

  @Test func changingTheKindOfAnUnnamedBlockNamesItAfterTheNewKind() {
    var draft = RoutineDraft(deepWork)
    let id = deepWork.blocks[1].id
    draft.setBlockName("", forBlock: id)

    draft.setKind(.focus, forBlock: id)

    #expect(draft.routine.blocks[1].kind == .focus)
    #expect(draft.routine.blocks[1].name == "Focus")
  }

  @Test func durationTextAppliesWhenItParsesAndOtherwiseKeepsTheLastValidDuration() {
    var draft = RoutineDraft(deepWork)
    let id = deepWork.blocks[0].id

    draft.setDuration("1h30m", forBlock: id)
    #expect(draft.routine.blocks[0].duration == 5_400)
    #expect(draft.durationProblem(id) == nil)

    draft.setDuration("soon", forBlock: id)
    #expect(draft.routine.blocks[0].duration == 5_400)
    #expect(draft.duration(id) == "soon")
    #expect(draft.durationProblem(id) == .unreadableDuration)
  }

  @Test func tidyingRewritesAValidDurationAndLeavesAnInvalidOneForTheUserToFix() {
    var draft = RoutineDraft(deepWork)
    let id = deepWork.blocks[0].id

    draft.setDuration("90m", forBlock: id)
    draft.tidyDuration(forBlock: id)
    #expect(draft.duration(id) == "1h 30m")

    draft.setDuration("", forBlock: id)
    draft.tidyDuration(forBlock: id)
    #expect(draft.duration(id) == "")
    #expect(draft.durationProblem(id) == .unreadableDuration)
  }

  @Test func repetitionAndAutoAdvanceApplyAtOnce() {
    var draft = RoutineDraft(deepWork)

    draft.setRepetition(.times(3))
    draft.setAutoAdvance(false)

    #expect(draft.routine.repetition == .times(3))
    #expect(!draft.routine.autoAdvance)
  }

  @Test func addingAfterFocusOffersABreakAndAfterABreakOffersFocus() {
    var draft = RoutineDraft(Routine(name: "R", blocks: [block("Work", 1_500)]))

    let breakID = draft.addBlock()
    draft.addBlock()

    #expect(draft.routine.blocks.map(\.kind) == [.focus, .rest, .focus])
    #expect(draft.routine.blocks[1].name == "Break")
    #expect(draft.blockName(breakID) == "Break")
    #expect(draft.duration(breakID) == "5m")
    #expect(draft.routine.blocks[2].duration == 1_500)
  }

  @Test func theLastBlockCannotBeRemoved() {
    var draft = RoutineDraft(Routine(name: "R", blocks: [block("Work", 1_500), block("Rest", .rest, 300)]))
    #expect(draft.canRemoveBlocks)

    draft.removeBlock(id: draft.routine.blocks[1].id)
    #expect(!draft.canRemoveBlocks)

    draft.removeBlock(id: draft.routine.blocks[0].id)
    #expect(draft.routine.blocks.count == 1)
  }

  @Test func movingABlockUpAndDownStaysInBounds() {
    var draft = RoutineDraft(deepWork)
    let breakID = draft.routine.blocks[1].id

    draft.moveBlock(id: breakID, by: -1)
    #expect(draft.routine.blocks.first?.id == breakID)

    draft.moveBlock(id: breakID, by: -1)
    #expect(draft.routine.blocks.first?.id == breakID)

    draft.moveBlock(id: draft.routine.blocks.last!.id, by: 1)
    #expect(draft.routine.blocks.count == 5)
  }

  @Test func dragReorderFollowsListMoveSemantics() {
    var draft = RoutineDraft(deepWork)
    let first = draft.routine.blocks[0].id

    draft.moveBlocks(fromOffsets: IndexSet(integer: 0), toOffset: 3)

    #expect(draft.routine.blocks.firstIndex { $0.id == first } == 2)
  }

  @Test(arguments: [
    (Routine.Repetition.once, "7h 20m"),
    (.times(3), "3 rounds of 7h 20m, 22h in all"),
    (.forever, "7h 20m a round, repeats until you stop"),
  ])
  func lengthSummaryReadsPlainly(repetition: Routine.Repetition, expected: String) {
    var draft = RoutineDraft(deepWork)
    draft.setRepetition(repetition)

    #expect(draft.lengthSummary == expected)
  }
}

@Suite("Shape strip layout")
struct StripLayoutTests {
  @Test func widthsAreProportionalToDurationsWithSpacingTakenOut() {
    let widths = StripLayout.widths(for: [100, 300], in: 102, spacing: 2, minimum: 0)

    #expect(widths == [25, 75])
  }

  @Test func shortBlocksGetTheMinimumAndTheRestShareWhatIsLeft() {
    let widths = StripLayout.widths(for: [7_200, 60, 7_200], in: 204, spacing: 2, minimum: 6)

    #expect(widths[1] == 6)
    #expect(widths[0] == widths[2])
    #expect(abs(widths.reduce(0, +) - 200) < 0.0001)
  }

  @Test func tooManyBlocksForTheMinimumShareTheWidthEqually() {
    #expect(StripLayout.widths(for: [1, 100, 1], in: 12, spacing: 0, minimum: 6) == [4, 4, 4])
  }

  @Test func zeroTotalSharesEquallyAndNoBlocksIsEmpty() {
    #expect(StripLayout.widths(for: [0, 0], in: 10, spacing: 0, minimum: 0) == [5, 5])
    #expect(StripLayout.widths(for: [], in: 10, spacing: 2, minimum: 1).isEmpty)
  }
}
