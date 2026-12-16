import Foundation
import Testing
import StintCore

@Suite("Routine draft")
struct RoutineDraftTests {
  let deepWork = Routine.deepWorkDay()

  @Test func freshDraftHasNoChangesAndCanBeSavedAsIs() {
    let draft = RoutineDraft(deepWork)

    #expect(!draft.hasChanges)
    #expect(draft.problem == nil)
    #expect(draft.saved == deepWork)
  }

  @Test func addingAfterFocusOffersABreakAndAfterABreakOffersFocus() {
    var draft = RoutineDraft(Routine(name: "R", blocks: [block("Work", 1_500)]))

    draft.addBlock()
    draft.addBlock()

    #expect(draft.routine.blocks.map(\.kind) == [.focus, .rest, .focus])
    #expect(draft.routine.blocks[1].name == "Break")
    #expect(draft.routine.blocks[1].duration == 300)
    #expect(draft.routine.blocks[2].duration == 1_500)
    #expect(draft.hasChanges)
  }

  @Test func removingTheLastBlockIsAProblemThatBlocksSaving() {
    var draft = RoutineDraft(Routine(name: "R", blocks: [block("Work", 1_500)]))

    draft.removeBlock(id: draft.routine.blocks[0].id)

    #expect(draft.problem == .noBlocks)
    #expect(!draft.canSave)
  }

  @Test func blankNameIsAProblem() {
    var draft = RoutineDraft(deepWork)

    draft.routine.name = "   "

    #expect(draft.problem == .unnamed)
    #expect(!draft.canSave)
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

  @Test func durationTextIsParsedAndBadTextLeavesTheDurationAlone() {
    var draft = RoutineDraft(deepWork)
    let id = draft.routine.blocks[0].id

    let accepted = draft.setDuration("1h30m", forBlock: id)
    #expect(accepted)
    #expect(draft.routine.blocks[0].duration == 5_400)

    let rejected = !draft.setDuration("soon", forBlock: id)
    #expect(rejected)
    #expect(draft.routine.blocks[0].duration == 5_400)
  }

  @Test func savingTrimsNamesAndNamesUnnamedBlocksByKind() {
    var draft = RoutineDraft(Routine(name: "R", blocks: [block("", 600), block(" ", .rest, 60)]))
    draft.routine.name = "  Morning  "

    #expect(draft.saved.name == "Morning")
    #expect(draft.saved.blocks.map(\.name) == ["Focus", "Break"])
    #expect(draft.saved.id == draft.original.id)
  }

  @Test func revertRestoresTheOriginal() {
    var draft = RoutineDraft(deepWork)
    draft.addBlock()
    draft.routine.autoAdvance = false

    draft.revert()

    #expect(!draft.hasChanges)
  }

  @Test(arguments: [
    (Routine.Repetition.once, "7h 20m"),
    (.times(3), "3 rounds of 7h 20m, 22h in all"),
    (.forever, "7h 20m a round, repeats until you stop"),
  ])
  func lengthSummaryReadsPlainly(repetition: Routine.Repetition, expected: String) {
    var draft = RoutineDraft(deepWork)
    draft.routine.repetition = repetition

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
