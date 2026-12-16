import Foundation
import Testing
@testable import TimacMac

struct SingleInstanceTests {
  let me = AppInstance(pid: 500, startedAt: Date(timeIntervalSinceReferenceDate: 100))

  @Test func aloneItKeepsRunning() {
    #expect(SingleInstance.instanceToYield(to: [], as: me) == nil)
  }

  @Test func itYieldsToTheInstanceThatStartedFirst() {
    let older = AppInstance(pid: 900, startedAt: me.startedAt - 60)
    let oldest = AppInstance(pid: 950, startedAt: me.startedAt - 600)

    #expect(SingleInstance.instanceToYield(to: [older, oldest], as: me) == oldest)
  }

  @Test func aNewerInstanceYieldsToItSoItKeepsRunning() {
    let newer = AppInstance(pid: 400, startedAt: me.startedAt + 1)

    #expect(SingleInstance.instanceToYield(to: [newer], as: me) == nil)
  }

  @Test func twoStartedAtTheSameInstantAgreeByProcessID() {
    let twin = AppInstance(pid: 499, startedAt: me.startedAt)

    #expect(SingleInstance.instanceToYield(to: [twin], as: me) == twin)
    #expect(SingleInstance.instanceToYield(to: [me], as: twin) == nil)
  }

  @Test func aHandoffCarriesItsURLsAndAnEmptyOneMeansReopen() {
    let urls = [URL(string: "timac://pause")!, URL(string: "timac://timer?duration=5m")!]

    #expect(Handoff.urls(from: Handoff.userInfo(for: urls)) == urls)
    #expect(Handoff.urls(from: Handoff.userInfo(for: [])) == [])
    #expect(Handoff.urls(from: nil) == [])
  }
}
