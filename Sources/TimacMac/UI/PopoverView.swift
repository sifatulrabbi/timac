import TimacCore
import SwiftUI

enum PopoverFocus: Hashable {
  case durationEntry
  case clock

  static func target(for status: SessionStatus?) -> PopoverFocus {
    status == nil ? .durationEntry : .clock
  }
}

package struct PopoverView: View {
  static let width: CGFloat = 340
  static let horizontalPadding: CGFloat = 18
  static let contentWidth = width - 2 * horizontalPadding

  let controller: TimerController
  let notices: DataFileNotices
  let actions: ShellActions
  @FocusState private var focus: PopoverFocus?

  package init(controller: TimerController, notices: DataFileNotices, actions: ShellActions) {
    self.controller = controller
    self.notices = notices
    self.actions = actions
  }

  package var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      if !notices.issues.isEmpty {
        DataFileNotice(notices: notices, actions: actions)
          .padding(.bottom, 14)
      }
      if controller.notificationAuthorization == .denied {
        NotificationsDeniedNotice(actions: actions)
          .padding(.bottom, 14)
      }
      if let snapshot = controller.snapshot {
        ActiveSessionView(controller: controller, snapshot: snapshot, focus: $focus)
      } else {
        IdleView(controller: controller, focus: $focus)
      }
      Footer(controller: controller, actions: actions)
        .padding(.top, 16)
    }
    .padding(.horizontal, Self.horizontalPadding)
    .padding(.top, 16)
    .padding(.bottom, 12)
    .frame(width: Self.width)
    .tint(Theme.lamp)
    .defaultFocus($focus, PopoverFocus.target(for: controller.snapshot?.status))
    .onChange(of: controller.snapshot?.status) { _, status in
      let target = PopoverFocus.target(for: status)
      Task { @MainActor in focus = target }
    }
  }
}

private struct NotificationsDeniedNotice: View {
  let actions: ShellActions

  var body: some View {
    HStack(alignment: .firstTextBaseline, spacing: 8) {
      Image(systemName: "bell.slash")
        .foregroundStyle(.secondary)
      VStack(alignment: .leading, spacing: 3) {
        Text("Notifications are off")
          .font(.system(size: 12, weight: .semibold))
        Text("Timac will chime at the end of each block instead of showing a banner.")
          .font(.system(size: 11))
          .foregroundStyle(.secondary)
          .fixedSize(horizontal: false, vertical: true)
        Button("Turn them on in System Settings") { actions.openNotificationSettings() }
          .buttonStyle(.plain)
          .foregroundStyle(Theme.lampInk)
          .font(.system(size: 11))
          .focusable(false)
      }
    }
    .padding(10)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 8))
  }
}

private struct DataFileNotice: View {
  let notices: DataFileNotices
  let actions: ShellActions

  var body: some View {
    HStack(alignment: .firstTextBaseline, spacing: 8) {
      Image(systemName: "doc.badge.exclamationmark")
        .foregroundStyle(.secondary)
      VStack(alignment: .leading, spacing: 3) {
        Text(notices.issues.count == 1 ? "A data file needed attention" : "Some data files needed attention")
          .font(.system(size: 12, weight: .semibold))
        ForEach(notices.issues, id: \.self) { issue in
          Text(issue.message)
            .font(.system(size: 11))
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
        }
        Text("In \((notices.directory.path(percentEncoded: false) as NSString).abbreviatingWithTildeInPath)")
          .font(.system(size: 11))
          .foregroundStyle(.tertiary)
          .lineLimit(1)
          .truncationMode(.middle)
        HStack(spacing: 12) {
          if let first = notices.issues.first {
            Button("Show in Finder") { actions.revealInFinder(notices.location(of: first)) }
          }
          Button("Dismiss") { notices.dismiss() }
        }
        .buttonStyle(.plain)
        .foregroundStyle(Theme.lampInk)
        .font(.system(size: 11))
        .focusable(false)
      }
    }
    .padding(10)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 8))
  }
}

private struct ActiveSessionView: View {
  let controller: TimerController
  let snapshot: SessionSnapshot
  let focus: FocusState<PopoverFocus?>.Binding

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      header
      clock
        .padding(.top, 2)
      if let countdown = snapshot.countdown {
        ShapeStrip(
          blocks: countdown.blocks,
          position: .init(blockIndex: countdown.position.blockIndex, progress: countdown.progress),
          height: 8)
          .padding(.top, 6)
        CountdownDetails(snapshot: snapshot, countdown: countdown)
          .padding(.top, 8)
      } else {
        Text(statusText ?? "Counting up")
          .font(.system(size: 12))
          .foregroundStyle(.secondary)
          .padding(.top, 2)
      }
      SessionControls(controller: controller, snapshot: snapshot)
        .padding(.top, 14)
      if case .stopwatch(let laps) = snapshot.mode, !laps.isEmpty {
        LapList(laps: laps)
          .padding(.top, 12)
      }
    }
  }

  @ViewBuilder private var header: some View {
    if let countdown = snapshot.countdown {
      VStack(alignment: .leading, spacing: 3) {
        if !countdown.position.isSingleRun {
          HStack(alignment: .firstTextBaseline) {
            Text(snapshot.title)
              .foregroundStyle(.secondary)
            Spacer()
            Text(Self.positionText(countdown.position))
              .foregroundStyle(.tertiary)
              .monospacedDigit()
          }
          .font(.system(size: 12))
        }
        HStack(spacing: 7) {
          KindSwatch(kind: countdown.block.kind, size: 10)
          Text(countdown.block.name)
            .font(.system(size: 14, weight: .semibold))
            .foregroundStyle(Theme.ink(countdown.block.kind))
          if let tag = Theme.kindTag(for: countdown.block) {
            Text(tag)
              .font(.system(size: 12))
              .foregroundStyle(.tertiary)
          }
          if let music = controller.focusMusic {
            Spacer(minLength: 8)
            FocusMusicToggle(controller: controller, music: music)
          }
        }
      }
    } else {
      HStack(spacing: 7) {
        Image(systemName: "stopwatch")
          .font(.system(size: 11, weight: .semibold))
          .foregroundStyle(.secondary)
        Text(snapshot.title)
          .font(.system(size: 14, weight: .semibold))
      }
    }
  }

  private var clock: some View {
    Text(DurationFormat.clock(snapshot.clock))
      .font(.system(size: 58, weight: .light))
      .monospacedDigit()
      .tracking(-1.5)
      .foregroundStyle(snapshot.status == .running ? .primary : .secondary)
      .contentTransition(.numericText(countsDown: snapshot.clock.direction == .down))
      .lineLimit(1)
      .minimumScaleFactor(0.6)
      .focusable(interactions: .edit)
      .focusEffectDisabled()
      .focused(focus, equals: .clock)
      .accessibilityLabel("Time \(snapshot.clock.direction == .down ? "left" : "elapsed"): \(DurationFormat.clock(snapshot.clock))")
  }

  private var statusText: String? {
    switch snapshot.status {
    case .paused: "Paused"
    case .awaitingUser, .running, .finished: nil
    }
  }

  static func positionText(_ position: RoutinePosition) -> String {
    let block = "Block \(position.blockIndex + 1) of \(position.blockCount)"
    switch position.cycleCount {
    case .some(1): return block
    case .some(let count): return "Round \(position.cycleIndex + 1) of \(count), \(block.lowercased())"
    case .none: return "Round \(position.cycleIndex + 1), \(block.lowercased())"
    }
  }
}

private struct FocusMusicToggle: View {
  let controller: TimerController
  let music: FocusMusic

  var body: some View {
    let label = music.isSilenced ? "Play focus music" : "Silence focus music"
    Button { controller.setMusicSilenced(!music.isSilenced) } label: {
      Image(systemName: music.isSilenced ? "speaker.slash.fill" : "speaker.wave.2.fill")
        .font(.system(size: 11))
        .foregroundStyle(music.isSilenced ? .tertiary : .secondary)
        .frame(width: 16, height: 16)
    }
    .buttonStyle(.plain)
    .focusable(false)
    .help(label)
    .accessibilityLabel(label)
  }
}

private struct CountdownDetails: View {
  let snapshot: SessionSnapshot
  let countdown: SessionSnapshot.Countdown

  var body: some View {
    HStack(alignment: .firstTextBaseline) {
      nextText
      Spacer(minLength: 8)
      statusText
    }
    .font(.system(size: 12))
    .lineLimit(1)
  }

  @ViewBuilder private var nextText: some View {
    if let next = countdown.next {
      HStack(spacing: 5) {
        Text("Up next")
          .foregroundStyle(.secondary)
        KindSwatch(kind: next.kind, size: 7)
        Text("\(next.name), \(DurationFormat.compact(next.duration))")
          .foregroundStyle(.primary)
      }
    } else if !countdown.position.isSingleRun {
      Text("Last block")
        .foregroundStyle(.secondary)
    } else {
      Text(DurationFormat.compact(countdown.block.duration) + " " + Theme.kindName(countdown.block.kind).lowercased())
        .foregroundStyle(.secondary)
    }
  }

  @ViewBuilder private var statusText: some View {
    switch snapshot.status {
    case .running:
      if let endsAt = countdown.endsAt {
        Text("ends \(endsAt.formatted(date: .omitted, time: .shortened))")
          .foregroundStyle(.secondary)
          .monospacedDigit()
      }
    case .paused:
      Text("Paused")
        .foregroundStyle(.secondary)
    case .awaitingUser:
      Text("Ready when you are")
        .foregroundStyle(Theme.ink(countdown.block.kind))
    case .finished:
      EmptyView()
    }
  }
}

struct SessionControls: View {
  let controller: TimerController
  let snapshot: SessionSnapshot

  private var kind: BlockKind? { snapshot.countdown?.block.kind }

  var body: some View {
    HStack(spacing: 6) {
      primary
      if snapshot.countdown != nil {
        if snapshot.status != .awaitingUser {
          HStack(spacing: 2) {
            adjust("−1m", by: -60)
            adjust("+1m", by: 60)
            adjust("+5m", by: 300)
          }
        }
      } else {
        Button("Lap") { controller.lap() }
          .buttonStyle(QuietButtonStyle())
          .disabled(snapshot.status != .running)
      }
      Spacer(minLength: 0)
      if snapshot.countdown?.next != nil {
        iconButton("Skip to the next block", systemImage: "forward.end.fill") { controller.skip() }
      }
      iconButton("Stop", systemImage: "stop.fill") { controller.stop() }
    }
  }

  @ViewBuilder private var primary: some View {
    switch snapshot.status {
    case .running:
      Button("Pause") { controller.pause() }
        .buttonStyle(PrimaryButtonStyle(kind: kind))
    case .awaitingUser:
      Button("Start \(snapshot.countdown?.block.name ?? "next")") { controller.resume() }
        .buttonStyle(PrimaryButtonStyle(kind: kind))
    case .paused, .finished:
      Button("Resume") { controller.resume() }
        .buttonStyle(PrimaryButtonStyle(kind: kind))
    }
  }

  private func adjust(_ title: String, by seconds: TimeInterval) -> some View {
    Button(title) { controller.addTime(seconds) }
      .buttonStyle(QuietButtonStyle())
      .accessibilityLabel(seconds < 0 ? "Remove \(Int(-seconds / 60)) minute" : "Add \(Int(seconds / 60)) minutes")
  }

  private func iconButton(_ label: String, systemImage: String, action: @escaping () -> Void) -> some View {
    Button(action: action) {
      Image(systemName: systemImage)
        .font(.system(size: 11))
        .frame(width: 16, height: 16)
    }
    .buttonStyle(QuietButtonStyle())
    .help(label)
    .accessibilityLabel(label)
  }
}

struct PrimaryButtonStyle: ButtonStyle {
  let kind: BlockKind?
  @Environment(\.isEnabled) private var isEnabled

  func makeBody(configuration: Configuration) -> some View {
    configuration.label
      .font(.system(size: 13, weight: .semibold))
      .lineLimit(1)
      .truncationMode(.tail)
      .foregroundStyle(kind.map(Theme.onFill) ?? Color(nsColor: .windowBackgroundColor))
      .padding(.horizontal, 16)
      .frame(minWidth: 78, minHeight: 28)
      .background(kind.map(Theme.fill) ?? Color.primary, in: Capsule())
      .opacity(configuration.isPressed ? 0.75 : isEnabled ? 1 : 0.4)
      .contentShape(Capsule())
  }
}

struct QuietButtonStyle: ButtonStyle {
  @Environment(\.isEnabled) private var isEnabled

  func makeBody(configuration: Configuration) -> some View {
    configuration.label
      .font(.system(size: 12, weight: .medium))
      .monospacedDigit()
      .lineLimit(1)
      .fixedSize()
      .padding(.horizontal, 8)
      .frame(minHeight: 26)
      .background(Color.primary.opacity(configuration.isPressed ? 0.16 : 0.07), in: Capsule())
      .opacity(isEnabled ? 1 : 0.4)
      .contentShape(Capsule())
  }
}

private struct LapList: View {
  let laps: [Lap]
  private static let shown = 5

  var body: some View {
    let fastest = laps.count > 1 ? laps.map(\.split).min() : nil
    VStack(spacing: 0) {
      ForEach(laps.suffix(Self.shown).reversed(), id: \.number) { lap in
        HStack {
          Text("Lap \(lap.number)")
            .foregroundStyle(.secondary)
          if lap.split == fastest {
            Text("fastest")
              .font(.system(size: 10, weight: .medium))
              .foregroundStyle(Theme.lampInk)
          }
          Spacer()
          Text(Self.clock(lap.split))
          Text(Self.clock(lap.total))
            .foregroundStyle(.tertiary)
            .frame(width: 64, alignment: .trailing)
        }
        .font(.system(size: 12).monospacedDigit())
        .padding(.vertical, 4)
        Divider().opacity(0.5)
      }
      if laps.count > Self.shown {
        Text("\(laps.count - Self.shown) earlier")
          .font(.system(size: 11))
          .foregroundStyle(.tertiary)
          .frame(maxWidth: .infinity, alignment: .leading)
          .padding(.top, 4)
      }
    }
  }

  private static func clock(_ duration: TimeInterval) -> String {
    DurationFormat.clock(ClockReading(duration, direction: .up))
  }
}

private struct IdleView: View {
  let controller: TimerController
  let focus: FocusState<PopoverFocus?>.Binding
  @ViewState private var durationText = ""

  private static let timerPresets: [TimeInterval] = [5 * 60, 10 * 60, 15 * 60, 25 * 60, 45 * 60, 3600]
  private static let focusPresets: [TimeInterval] = [3600, 90 * 60, 2 * 3600, 3 * 3600]

  private var typedDuration: TimeInterval? { DurationFormat.parse(durationText) }

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      if let finished = controller.lastFinished {
        FinishedBanner(controller: controller, summary: finished)
          .padding(.bottom, 14)
      }
      Text(controller.lastFinished == nil ? "What's next?" : "Or start something else")
        .font(.system(size: 15, weight: .semibold))
      durationEntry
        .padding(.top, 10)
      Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 10, verticalSpacing: 8) {
        GridRow {
          rowLabel("Timer")
          chips(Self.timerPresets, kind: nil) { controller.startTimer(duration: $0) }
        }
        GridRow {
          rowLabel("Focus")
          chips(Self.focusPresets, kind: .focus) { controller.startFocusBlock(duration: $0) }
        }
        GridRow {
          rowLabel("Other")
          HStack(spacing: 4) {
            Button("Stopwatch") { controller.startStopwatch() }
            Button("Pomodoro \(pomodoroSummary)") { controller.startPomodoro() }
          }
          .buttonStyle(QuietButtonStyle())
        }
      }
      .padding(.top, 12)
      if !controller.routines.isEmpty {
        Text("Routines")
          .font(.system(size: 12, weight: .semibold))
          .foregroundStyle(.secondary)
          .padding(.top, 18)
          .padding(.bottom, 4)
        VStack(spacing: 2) {
          ForEach(controller.routines) { routine in
            RoutineRow(routine: routine) { controller.startRoutine(routine) }
          }
        }
        .padding(.horizontal, -8)
      }
    }
  }

  private var durationEntry: some View {
    HStack(spacing: 6) {
      TextField("How long? 25m, 1:30:00, 2d", text: $durationText)
        .textFieldStyle(.plain)
        .font(.system(size: 13))
        .focused(focus, equals: .durationEntry)
        .onSubmit(startTypedTimer)
        .padding(.horizontal, 10)
        .frame(height: 30)
        .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 8))
        .overlay {
          RoundedRectangle(cornerRadius: 8)
            .strokeBorder(focus.wrappedValue == .durationEntry ? Theme.lamp.opacity(0.6) : .clear, lineWidth: 1)
        }
      if let typedDuration {
        Button("Start \(DurationFormat.compact(typedDuration))", action: startTypedTimer)
          .buttonStyle(PrimaryButtonStyle(kind: nil))
          .focusable(false)
      }
    }
  }

  private var pomodoroSummary: String {
    let config = controller.settings.pomodoro
    return "\(DurationFormat.compact(config.focus))/\(DurationFormat.compact(config.shortBreak))"
  }

  private func rowLabel(_ text: String) -> some View {
    Text(text)
      .font(.system(size: 12))
      .foregroundStyle(.secondary)
      .gridColumnAlignment(.leading)
  }

  private func chips(_ durations: [TimeInterval], kind: BlockKind?, start: @escaping (TimeInterval) -> Void) -> some View {
    HStack(spacing: 4) {
      ForEach(durations, id: \.self) { duration in
        Button(DurationFormat.compact(duration).replacingOccurrences(of: " ", with: "")) { start(duration) }
          .buttonStyle(ChipButtonStyle(kind: kind))
      }
    }
  }

  private func startTypedTimer() {
    guard let typedDuration else { return }
    if controller.startTimer(duration: typedDuration) { durationText = "" }
  }
}

struct ChipButtonStyle: ButtonStyle {
  let kind: BlockKind?

  func makeBody(configuration: Configuration) -> some View {
    configuration.label
      .font(.system(size: 12, weight: .medium))
      .monospacedDigit()
      .foregroundStyle(kind.map(Theme.ink) ?? .primary)
      .lineLimit(1)
      .fixedSize()
      .padding(.horizontal, 8)
      .frame(minWidth: 32, minHeight: 24)
      .background(background(pressed: configuration.isPressed), in: Capsule())
      .contentShape(Capsule())
  }

  private func background(pressed: Bool) -> Color {
    let base = kind.map(Theme.fill) ?? .primary
    let opacity = kind == nil ? 0.07 : 0.16
    return base.opacity(pressed ? opacity * 2 : opacity)
  }
}

private struct RoutineRow: View {
  let routine: Routine
  let start: () -> Void
  @ViewState private var isHovered = false

  var body: some View {
    Button(action: start) {
      VStack(alignment: .leading, spacing: 5) {
        HStack(alignment: .firstTextBaseline) {
          Text(routine.name)
            .font(.system(size: 13, weight: .medium))
            .lineLimit(1)
          Spacer()
          Text(routine.totalDuration.map(DurationFormat.compact) ?? "repeats")
            .font(.system(size: 12))
            .foregroundStyle(.secondary)
            .monospacedDigit()
        }
        ShapeStrip(blocks: routine.blocks, height: 5, spacing: 1.5, minimumSegment: 3)
      }
      .padding(.horizontal, 8)
      .padding(.vertical, 6)
      .background(Color.primary.opacity(isHovered ? 0.06 : 0), in: RoundedRectangle(cornerRadius: 7))
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .disabled(!routine.isRunnable)
    .onHover { isHovered = $0 }
    .help("Start \(routine.name)")
  }
}

private struct FinishedBanner: View {
  let controller: TimerController
  let summary: SessionSummary

  var body: some View {
    HStack(spacing: 10) {
      Image(systemName: summary.completed ? "checkmark.circle.fill" : "stop.circle")
        .font(.system(size: 18))
        .foregroundStyle(summary.completed ? Theme.lamp : Color.secondary)
      VStack(alignment: .leading, spacing: 1) {
        Text(summary.title)
          .font(.system(size: 13, weight: .semibold))
          .lineLimit(1)
        Text(summary.completed ? "All done" : "Stopped early")
          .font(.system(size: 11))
          .foregroundStyle(.secondary)
      }
      Spacer(minLength: 4)
      Button("Run again") { controller.runAgain() }
        .buttonStyle(QuietButtonStyle())
      Button {
        controller.dismissSummary()
      } label: {
        Image(systemName: "xmark")
          .font(.system(size: 9, weight: .bold))
          .foregroundStyle(.secondary)
          .frame(width: 18, height: 18)
      }
      .buttonStyle(.plain)
      .help("Dismiss")
      .accessibilityLabel("Dismiss")
    }
    .padding(10)
    .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 10))
  }
}

private struct Footer: View {
  let controller: TimerController
  let actions: ShellActions

  var body: some View {
    VStack(spacing: 10) {
      Divider()
      HStack(spacing: 6) {
        KindSwatch(kind: .focus, size: 8)
        Text("Focus today")
          .foregroundStyle(.secondary)
        Text(controller.todayFocus < 60 ? "none yet" : DurationFormat.compact((controller.todayFocus / 60).rounded(.down) * 60))
          .monospacedDigit()
        Spacer()
        Button("Open Timac") { actions.openMainWindow() }
          .buttonStyle(.plain)
          .foregroundStyle(.secondary)
        Button {
          actions.quit()
        } label: {
          Image(systemName: "power")
            .foregroundStyle(.secondary)
        }
        .buttonStyle(.plain)
        .help("Quit Timac")
        .accessibilityLabel("Quit Timac")
        .padding(.leading, 6)
      }
      .font(.system(size: 12))
    }
  }
}
