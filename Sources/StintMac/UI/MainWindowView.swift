import StintCore
import SwiftUI

struct MainWindowView: View {
  let controller: TimerController
  let actions: ShellActions

  var body: some View {
    TabView {
      Tab("Routines", systemImage: "list.bullet") {
        RoutinesView(controller: controller)
      }
      Tab("Pomodoro", systemImage: "timer") {
        PomodoroSettingsView(controller: controller)
      }
      Tab("General", systemImage: "gearshape") {
        GeneralSettingsView(controller: controller, actions: actions)
      }
    }
    .padding()
    .frame(minWidth: 640, minHeight: 420)
  }
}

private struct RoutinesView: View {
  let controller: TimerController
  @ViewState private var selection: Routine.ID?

  var body: some View {
    HSplitView {
      VStack(spacing: 0) {
        List(selection: $selection) {
          ForEach(controller.routines) { routine in
            Text(routine.name).tag(routine.id)
          }
          .onMove { controller.moveRoutines(fromOffsets: $0, toOffset: $1) }
        }
        HStack {
          Button("Add", systemImage: "plus") { addRoutine() }
          Button("Remove", systemImage: "minus") { removeSelected() }
            .disabled(selection == nil)
          Spacer()
        }
        .labelStyle(.iconOnly)
        .buttonStyle(.borderless)
        .padding(6)
      }
      .frame(minWidth: 180, maxWidth: 240)

      Group {
        if let routine = controller.routines.first(where: { $0.id == selection }) {
          RoutineEditor(routine: routine, controller: controller)
            .id(routine.id)
        } else {
          Text("Select a routine").foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
      }
      .frame(minWidth: 380)
    }
  }

  private func addRoutine() {
    let routine = Routine(name: "New Routine", blocks: [Block(name: "Focus", kind: .focus, duration: 25 * 60)])
    controller.createRoutine(routine)
    selection = routine.id
  }

  private func removeSelected() {
    guard let selection else { return }
    controller.deleteRoutine(id: selection)
    self.selection = nil
  }
}

private struct RoutineEditor: View {
  let controller: TimerController
  @ViewState private var draft: Routine
  private let original: Routine

  init(routine: Routine, controller: TimerController) {
    self.controller = controller
    original = routine
    _draft = ViewState(initialValue: routine)
  }

  var body: some View {
    Form {
      TextField("Name", text: $draft.name)
      Section("Blocks") {
        ForEach($draft.blocks) { $block in
          HStack {
            TextField("Name", text: $block.name)
            Picker("Kind", selection: $block.kind) {
              Text("Focus").tag(BlockKind.focus)
              Text("Rest").tag(BlockKind.rest)
            }
            .labelsHidden()
            .frame(width: 90)
            DurationField(duration: $block.duration)
              .frame(width: 90)
            Button("Move up", systemImage: "arrow.up") { moveBlock(block.id, by: -1) }
              .disabled(draft.blocks.first?.id == block.id)
            Button("Remove", systemImage: "trash") { draft.blocks.removeAll { $0.id == block.id } }
          }
          .labelStyle(.iconOnly)
          .buttonStyle(.borderless)
        }
        Button("Add block") {
          draft.blocks.append(Block(name: "Block", kind: .focus, duration: 25 * 60))
        }
      }
      Section("Behavior") {
        RepetitionPicker(repetition: $draft.repetition)
        Toggle("Start the next block automatically", isOn: $draft.autoAdvance)
        LabeledContent("Total length") {
          Text(draft.totalDuration.map(DurationFormat.compact) ?? "\(DurationFormat.compact(draft.cycleDuration)) per round, repeats")
        }
      }
      HStack {
        Spacer()
        Button("Revert") { draft = original }
          .disabled(draft == original)
        Button("Save") { controller.updateRoutine(draft) }
          .keyboardShortcut(.defaultAction)
          .disabled(draft == original || !draft.isRunnable)
      }
    }
    .formStyle(.grouped)
  }

  private func moveBlock(_ id: Block.ID, by offset: Int) {
    guard let index = draft.blocks.firstIndex(where: { $0.id == id }),
      draft.blocks.indices.contains(index + offset)
    else { return }
    draft.blocks.swapAt(index, index + offset)
  }
}

private struct RepetitionPicker: View {
  @Binding var repetition: Routine.Repetition

  private enum Choice: Hashable { case once, times, forever }

  var body: some View {
    HStack {
      Picker("Repeat", selection: choice) {
        Text("Once").tag(Choice.once)
        Text("Several times").tag(Choice.times)
        Text("Forever").tag(Choice.forever)
      }
      if case .times(let count) = repetition {
        Stepper("\(count) times", value: Binding(get: { count }, set: { repetition = .times($0) }), in: 2...99)
      }
    }
  }

  private var choice: Binding<Choice> {
    Binding {
      switch repetition {
      case .once: .once
      case .times: .times
      case .forever: .forever
      }
    } set: { newValue in
      switch newValue {
      case .once: repetition = .once
      case .times: repetition = .times(2)
      case .forever: repetition = .forever
      }
    }
  }
}

struct DurationField: View {
  @Binding var duration: TimeInterval
  @ViewState private var text = ""
  @FocusState private var isFocused: Bool

  var body: some View {
    TextField("Duration", text: $text)
      .focused($isFocused)
      .onAppear { text = DurationFormat.compact(duration) }
      .onSubmit(commit)
      .onChange(of: isFocused) { _, focused in if !focused { commit() } }
      .onChange(of: duration) { _, newValue in
        if !isFocused { text = DurationFormat.compact(newValue) }
      }
  }

  private func commit() {
    if let parsed = DurationFormat.parse(text) { duration = parsed }
    text = DurationFormat.compact(duration)
  }
}

private struct PomodoroSettingsView: View {
  let controller: TimerController

  var body: some View {
    Form {
      LabeledContent("Focus") { DurationField(duration: binding(\.focus)) }
      LabeledContent("Short break") { DurationField(duration: binding(\.shortBreak)) }
      LabeledContent("Long break") { DurationField(duration: binding(\.longBreak)) }
      Stepper(
        "Long break every \(controller.settings.pomodoro.roundsBeforeLongBreak) rounds",
        value: binding(\.roundsBeforeLongBreak), in: 1...12)
    }
    .formStyle(.grouped)
  }

  private func binding<Value>(_ keyPath: WritableKeyPath<PomodoroConfig, Value>) -> Binding<Value> {
    Binding {
      controller.settings.pomodoro[keyPath: keyPath]
    } set: { newValue in
      var settings = controller.settings
      settings.pomodoro[keyPath: keyPath] = newValue
      controller.updateSettings(settings)
    }
  }
}

private struct GeneralSettingsView: View {
  let controller: TimerController
  let actions: ShellActions
  @ViewState private var launchesAtLogin = false

  var body: some View {
    Form {
      Section("Menu bar") {
        Toggle("Show seconds", isOn: menuBarBinding(\.showsSeconds))
        Toggle("Show block name", isOn: menuBarBinding(\.showsBlockName))
      }
      Section("System") {
        Toggle("Launch at login", isOn: $launchesAtLogin)
          .onChange(of: launchesAtLogin) { _, wanted in
            guard wanted != actions.isLaunchAtLoginEnabled() else { return }
            actions.setLaunchAtLogin(wanted)
            launchesAtLogin = actions.isLaunchAtLoginEnabled()
          }
        LabeledContent("Notifications") {
          switch controller.notificationAuthorization {
          case .authorized: Text("On")
          case .notDetermined:
            Button("Allow notifications") {
              Task { await controller.requestNotificationAuthorization() }
            }
          case .denied:
            Button("Off, open System Settings") { actions.openNotificationSettings() }
          }
        }
      }
    }
    .formStyle(.grouped)
    .onAppear { launchesAtLogin = actions.isLaunchAtLoginEnabled() }
    .task { await controller.refreshNotificationAuthorization() }
  }

  private func menuBarBinding(_ keyPath: WritableKeyPath<MenuBarSettings, Bool>) -> Binding<Bool> {
    Binding {
      controller.settings.menuBar[keyPath: keyPath]
    } set: { newValue in
      var settings = controller.settings
      settings.menuBar[keyPath: keyPath] = newValue
      controller.updateSettings(settings)
    }
  }
}
