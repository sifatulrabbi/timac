import Foundation
import Observation

@MainActor
@Observable
public final class TimerController {
  public private(set) var routines: [Routine]
  public private(set) var settings: Settings
  public private(set) var notificationAuthorization: NotificationAuthorization = .notDetermined
  public private(set) var lastFinished: SessionSummary?
  private var session: Session?
  private var now: Date
  private var focusLoggedToday: TimeInterval = 0

  @ObservationIgnored private var focusDay: Date
  @ObservationIgnored private var syncedNotifications: [PlannedNotification]?
  @ObservationIgnored private var pendingWork: Task<Void, Never>?

  private let clock: any WallClock
  private let notifications: any NotificationScheduler
  private let sessionStore: any ValueStore<Session>
  private let routineStore: any ValueStore<[Routine]>
  private let settingsStore: any ValueStore<Settings>
  private let history: any HistoryStore
  private let chime: any Chime
  private let calendar: Calendar

  public init(
    clock: any WallClock,
    notifications: any NotificationScheduler,
    sessionStore: any ValueStore<Session>,
    routineStore: any ValueStore<[Routine]>,
    settingsStore: any ValueStore<Settings>,
    history: any HistoryStore,
    chime: any Chime,
    calendar: Calendar = .current
  ) {
    self.clock = clock
    self.notifications = notifications
    self.sessionStore = sessionStore
    self.routineStore = routineStore
    self.settingsStore = settingsStore
    self.history = history
    self.chime = chime
    self.calendar = calendar

    let launchedAt = clock.now()
    let savedRoutines = routineStore.load()
    now = launchedAt
    focusDay = calendar.startOfDay(for: launchedAt)
    settings = settingsStore.load() ?? Settings()
    routines = savedRoutines ?? [.pomodoro(.standard), .deepWorkDay()]
    if savedRoutines == nil { routineStore.save(routines) }
    focusLoggedToday = loggedFocus(on: focusDay)

    if var restored = sessionStore.load() {
      let eventsWhileAway = restored.advance(to: launchedAt)
      commit(restored, eventsWhileAway, chimesOnBoundary: false)
    }
    enqueue { controller in
      controller.notificationAuthorization = await controller.notifications.authorization()
    }
    syncNotifications(force: true)
  }

  public var snapshot: SessionSnapshot? {
    session?.snapshot(at: now)
  }

  public var menuBar: MenuBarContent {
    MenuBarContent(snapshot: snapshot, settings: settings.menuBar)
  }

  public var todayFocus: TimeInterval {
    guard let snapshot, snapshot.countdown?.block.kind == .focus else { return focusLoggedToday }
    return focusLoggedToday + snapshot.elapsed
  }

  public func tick() {
    readClock()
    guard var current = session else { return }
    let statusBefore = current.snapshot(at: now).status
    let events = current.advance(to: now)
    let changed = !events.isEmpty || current.snapshot(at: now).status != statusBefore
    commit(current, events, chimesOnBoundary: true, persists: changed)
  }

  public func settle() async {
    while let work = pendingWork {
      await work.value
      if pendingWork == work { pendingWork = nil }
    }
  }

  @discardableResult
  public func startTimer(duration: TimeInterval, name: String? = nil) -> Bool {
    start(.routine(.timer(duration: duration, name: Self.displayName(name, fallback: "Timer"))))
  }

  @discardableResult
  public func startFocusBlock(duration: TimeInterval, name: String? = nil) -> Bool {
    start(.routine(.focusBlock(duration: duration, name: Self.displayName(name, fallback: "Focus"))))
  }

  @discardableResult
  public func startStopwatch() -> Bool {
    start(.stopwatch)
  }

  @discardableResult
  public func startPomodoro() -> Bool {
    start(.routine(.pomodoro(settings.pomodoro)))
  }

  @discardableResult
  public func startRoutine(_ routine: Routine) -> Bool {
    start(.routine(routine))
  }

  @discardableResult
  public func runAgain() -> Bool {
    guard let plan = lastFinished?.plan else { return false }
    return start(plan)
  }

  public func dismissSummary() {
    lastFinished = nil
  }

  public func pause() { perform { $0.pause(at: $1) } }
  public func resume() { perform { $0.resume(at: $1) } }
  public func toggle() { perform { $0.toggle(at: $1) } }
  public func skip() { perform { $0.skip(at: $1) } }
  public func stop() { perform { $0.stop(at: $1) } }
  public func lap() { perform { $0.lap(at: $1) } }
  public func addTime(_ seconds: TimeInterval) { perform { $0.addTime(seconds, at: $1) } }

  public func createRoutine(_ routine: Routine) {
    routines.append(routine)
    routineStore.save(routines)
  }

  public func updateRoutine(_ routine: Routine) {
    guard let index = routines.firstIndex(where: { $0.id == routine.id }) else { return }
    routines[index] = routine
    routineStore.save(routines)
  }

  public func deleteRoutine(id: Routine.ID) {
    routines.removeAll { $0.id == id }
    routineStore.save(routines)
  }

  public func moveRoutines(fromOffsets source: IndexSet, toOffset destination: Int) {
    let moving = source.map { routines[$0] }
    let insertionIndex = destination - source.count(in: 0..<destination)
    var remaining = routines.enumerated().filter { !source.contains($0.offset) }.map(\.element)
    remaining.insert(contentsOf: moving, at: insertionIndex)
    routines = remaining
    routineStore.save(routines)
  }

  public func updateSettings(_ settings: Settings) {
    self.settings = settings
    settingsStore.save(settings)
  }

  public func refreshNotificationAuthorization() async {
    notificationAuthorization = await notifications.authorization()
    syncNotifications(force: true)
    await settle()
  }

  public func requestNotificationAuthorization() async {
    notificationAuthorization = await notifications.requestAuthorization()
    syncNotifications(force: true)
    await settle()
  }

  private func start(_ plan: Session.Plan) -> Bool {
    readClock()
    guard let started = Session.start(plan, at: now) else { return false }
    if var replaced = session {
      log(replaced.stop(at: now))
    }
    lastFinished = nil
    commit(started, [], chimesOnBoundary: false)
    return true
  }

  private func perform(_ command: (inout Session, Date) -> [SessionEvent]) {
    readClock()
    guard var current = session else { return }
    let events = command(&current, now)
    commit(current, events, chimesOnBoundary: true)
  }

  private func commit(_ updated: Session, _ events: [SessionEvent], chimesOnBoundary: Bool, persists: Bool = true) {
    log(events)
    if chimesOnBoundary, notificationAuthorization != .authorized, events.contains(where: Self.isCompletedBlock) {
      chime.play()
    }
    for case .finished(let completed) in events {
      lastFinished = SessionSummary(title: updated.title, plan: updated.plan, completed: completed)
    }
    session = updated.isFinished ? nil : updated
    if persists { sessionStore.save(session) }
    syncNotifications()
  }

  private func log(_ events: [SessionEvent]) {
    for case .blockEnded(let entry) in events {
      history.append(entry)
      if entry.kind == .focus, calendar.isDate(entry.end, inSameDayAs: focusDay) {
        focusLoggedToday += entry.activeDuration
      }
    }
  }

  private func readClock() {
    now = clock.now()
    let today = calendar.startOfDay(for: now)
    guard today != focusDay else { return }
    focusDay = today
    focusLoggedToday = loggedFocus(on: today)
  }

  private func loggedFocus(on day: Date) -> TimeInterval {
    let nextDay = calendar.date(byAdding: .day, value: 1, to: day) ?? day + 86_400
    return history.entries(endingIn: DateInterval(start: day, end: nextDay))
      .filter { $0.kind == .focus }
      .reduce(0) { $0 + $1.activeDuration }
  }

  private func syncNotifications(force: Bool = false) {
    let planned = NotificationPlan.notifications(for: snapshot)
    guard force || planned != syncedNotifications else { return }
    syncedNotifications = planned
    enqueue { controller in
      await controller.notifications.replacePending(with: planned)
    }
  }

  private func enqueue(_ work: @escaping @MainActor (TimerController) async -> Void) {
    let previous = pendingWork
    pendingWork = Task {
      await previous?.value
      await work(self)
    }
  }

  private static func isCompletedBlock(_ event: SessionEvent) -> Bool {
    if case .blockEnded(let entry) = event { return entry.completed }
    return false
  }

  private static func displayName(_ name: String?, fallback: String) -> String {
    let trimmed = name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    return trimmed.isEmpty ? fallback : trimmed
  }
}
