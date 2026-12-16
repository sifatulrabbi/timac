import StintCore
import SwiftUI

struct PopoverView: View {
  let controller: TimerController
  let actions: ShellActions

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      if controller.notificationAuthorization == .denied {
        NotificationsDeniedNotice(actions: actions)
      }
      if let snapshot = controller.snapshot {
        ActiveSessionView(controller: controller, snapshot: snapshot)
      } else {
        IdleView(controller: controller)
      }
      Divider()
      HStack {
        Text("Focus today: \(DurationFormat.compact(controller.todayFocus))")
          .font(.caption)
          .foregroundStyle(.secondary)
        Spacer()
        Button("Open Stint") { actions.openMainWindow() }
        Button("Quit") { actions.quit() }
      }
      .controlSize(.small)
    }
    .padding(16)
    .frame(width: 320)
  }
}

private struct NotificationsDeniedNotice: View {
  let actions: ShellActions

  var body: some View {
    VStack(alignment: .leading, spacing: 4) {
      Label("Notifications are off for Stint", systemImage: "bell.slash")
        .font(.callout.weight(.medium))
      Text("You will hear a chime at block boundaries instead of a banner.")
        .font(.caption)
        .foregroundStyle(.secondary)
      Button("Open System Settings") { actions.openNotificationSettings() }
        .buttonStyle(.link)
        .font(.caption)
    }
  }
}

private struct ActiveSessionView: View {
  let controller: TimerController
  let snapshot: SessionSnapshot

  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      Text(snapshot.title)
        .font(.headline)
      if let countdown = snapshot.countdown, countdown.block.name != snapshot.title {
        Text(countdown.block.name)
          .foregroundStyle(.secondary)
      }
      Text(DurationFormat.clock(snapshot.clock))
        .font(.system(size: 40, weight: .medium).monospacedDigit())
      if let countdown = snapshot.countdown {
        ProgressView(value: min(max(countdown.progress, 0), 1))
        if !countdown.position.isSingleRun {
          Text(positionText(countdown.position))
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        if let next = countdown.next {
          Text("Next: \(next.name), \(DurationFormat.compact(next.duration))")
            .font(.caption)
        }
      }
      statusLine
      controls
      if case .stopwatch(let laps) = snapshot.mode, !laps.isEmpty {
        LapList(laps: laps)
      }
    }
  }

  @ViewBuilder private var statusLine: some View {
    switch snapshot.status {
    case .paused: Text("Paused").font(.caption).foregroundStyle(.orange)
    case .awaitingUser: Text("Ready when you are").font(.caption).foregroundStyle(.orange)
    case .running, .finished: EmptyView()
    }
  }

  private var controls: some View {
    VStack(alignment: .leading, spacing: 8) {
      HStack {
        switch snapshot.status {
        case .running: Button("Pause") { controller.pause() }
        case .awaitingUser: Button("Start next") { controller.resume() }
        case .paused, .finished: Button("Resume") { controller.resume() }
        }
        if snapshot.countdown != nil {
          Button("Skip") { controller.skip() }
        } else {
          Button("Lap") { controller.lap() }
        }
        Button("Stop", role: .destructive) { controller.stop() }
      }
      if snapshot.countdown != nil {
        HStack {
          Button("−1m") { controller.addTime(-60) }
          Button("+1m") { controller.addTime(60) }
          Button("+5m") { controller.addTime(300) }
        }
        .controlSize(.small)
      }
    }
  }

  private func positionText(_ position: RoutinePosition) -> String {
    var parts = ["Block \(position.blockIndex + 1) of \(position.blockCount)"]
    switch position.cycleCount {
    case .some(1): break
    case .some(let count): parts.append("Round \(position.cycleIndex + 1) of \(count)")
    case .none: parts.append("Round \(position.cycleIndex + 1)")
    }
    return parts.joined(separator: " · ")
  }
}

private struct LapList: View {
  let laps: [Lap]

  var body: some View {
    VStack(alignment: .leading, spacing: 2) {
      ForEach(laps.reversed(), id: \.number) { lap in
        HStack {
          Text("Lap \(lap.number)")
          Spacer()
          Text(DurationFormat.clock(ClockReading(seconds: Int(lap.split), direction: .up)))
          Text(DurationFormat.clock(ClockReading(seconds: Int(lap.total), direction: .up)))
            .foregroundStyle(.secondary)
        }
        .font(.caption.monospacedDigit())
      }
    }
  }
}

private struct IdleView: View {
  let controller: TimerController
  @ViewState private var durationText = ""

  private static let timerPresets: [TimeInterval] = [5 * 60, 10 * 60, 15 * 60, 25 * 60, 45 * 60, 3600]
  private static let focusPresets: [TimeInterval] = [3600, 2 * 3600, 3 * 3600]

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      if let finished = controller.lastFinished {
        HStack {
          Text("\(finished.title) \(finished.completed ? "finished" : "stopped")")
            .font(.callout)
          Spacer()
          Button("Run again") { controller.runAgain() }
          Button("Dismiss") { controller.dismissSummary() }
        }
        .controlSize(.small)
      }

      section("Timer") {
        HStack {
          ForEach(Self.timerPresets, id: \.self) { duration in
            Button(DurationFormat.compact(duration)) { controller.startTimer(duration: duration) }
          }
        }
        .controlSize(.small)
        HStack {
          TextField("Duration, e.g. 25m or 1:30:00", text: $durationText)
            .onSubmit(startTypedTimer)
          Button("Start", action: startTypedTimer)
            .disabled(DurationFormat.parse(durationText) == nil)
        }
      }

      section("Focus block") {
        HStack {
          ForEach(Self.focusPresets, id: \.self) { duration in
            Button(DurationFormat.compact(duration)) { controller.startFocusBlock(duration: duration) }
          }
        }
        .controlSize(.small)
      }

      HStack {
        Button("Stopwatch") { controller.startStopwatch() }
        Button("Pomodoro") { controller.startPomodoro() }
      }

      if !controller.routines.isEmpty {
        section("Routines") {
          ForEach(controller.routines) { routine in
            Button {
              controller.startRoutine(routine)
            } label: {
              HStack {
                Text(routine.name)
                Spacer()
                Text(routine.totalDuration.map(DurationFormat.compact) ?? "Repeats")
                  .foregroundStyle(.secondary)
              }
            }
            .buttonStyle(.borderless)
            .disabled(!routine.isRunnable)
          }
        }
      }
    }
  }

  private func section(_ title: String, @ViewBuilder content: () -> some View) -> some View {
    VStack(alignment: .leading, spacing: 6) {
      Text(title).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
      content()
    }
  }

  private func startTypedTimer() {
    guard let duration = DurationFormat.parse(durationText) else { return }
    if controller.startTimer(duration: duration) { durationText = "" }
  }
}
