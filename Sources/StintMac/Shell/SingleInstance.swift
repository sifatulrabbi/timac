import AppKit
import Darwin

struct AppInstance: Equatable {
  let pid: pid_t
  let startedAt: Date
}

enum SingleInstance {
  static func instanceToYield(to others: [AppInstance], as me: AppInstance) -> AppInstance? {
    func order(_ instance: AppInstance) -> (Date, pid_t) { (instance.startedAt, instance.pid) }
    return others.filter { order($0) < order(me) }.min { order($0) < order($1) }
  }

  @MainActor
  static func runningInstanceToYieldTo(bundleIdentifier: String?) -> AppInstance? {
    guard let bundleIdentifier else { return nil }
    let ownPID = ProcessInfo.processInfo.processIdentifier
    guard let me = instance(pid: ownPID) else { return nil }
    let others = NSRunningApplication.runningApplications(withBundleIdentifier: bundleIdentifier)
      .filter { $0.processIdentifier != ownPID && !$0.isTerminated }
      .compactMap { instance(pid: $0.processIdentifier) }
    return instanceToYield(to: others, as: me)
  }

  private static func instance(pid: pid_t) -> AppInstance? {
    var info = kinfo_proc()
    var size = MemoryLayout<kinfo_proc>.stride
    var query: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_PID, pid]
    guard sysctl(&query, u_int(query.count), &info, &size, nil, 0) == 0, size > 0 else { return nil }
    let started = info.kp_proc.p_un.__p_starttime
    return AppInstance(
      pid: pid,
      startedAt: Date(timeIntervalSince1970: TimeInterval(started.tv_sec) + TimeInterval(started.tv_usec) / 1_000_000))
  }
}

enum Handoff {
  private static let name = Notification.Name("dev.sifatul.stint.handoff")
  private static let urlsKey = "urls"

  static func userInfo(for urls: [URL]) -> [String: [String]] {
    [urlsKey: urls.map(\.absoluteString)]
  }

  static func urls(from userInfo: [AnyHashable: Any]?) -> [URL] {
    (userInfo?[urlsKey] as? [String] ?? []).compactMap(URL.init(string:))
  }

  static func send(_ urls: [URL]) {
    DistributedNotificationCenter.default().postNotificationName(
      name, object: nil, userInfo: userInfo(for: urls), deliverImmediately: true)
  }

  static func receive(_ handle: @escaping @MainActor ([URL]) -> Void) -> any NSObjectProtocol {
    DistributedNotificationCenter.default().addObserver(forName: name, object: nil, queue: .main) { notification in
      let urls = urls(from: notification.userInfo)
      MainActor.assumeIsolated { handle(urls) }
    }
  }
}
