import TimacCore
import SwiftUI

package enum MainSection: Hashable {
  case routine(Routine.ID)
  case pomodoro
  case general
}

@MainActor
@Observable
package final class MainWindowNavigation {
  package var selection: MainSection?

  package init(selection: MainSection?) {
    self.selection = selection
  }

  package static func opening(_ controller: TimerController) -> MainWindowNavigation {
    MainWindowNavigation(selection: controller.routines.first.map { .routine($0.id) } ?? .general)
  }
}

package struct MainWindowView: View {
  let controller: TimerController
  let actions: ShellActions
  @Bindable var navigation: MainWindowNavigation
  @FocusState private var sidebarHasFocus: Bool

  package init(controller: TimerController, actions: ShellActions, navigation: MainWindowNavigation) {
    self.controller = controller
    self.actions = actions
    self.navigation = navigation
  }

  package var body: some View {
    HStack(spacing: 0) {
      Sidebar(controller: controller, selection: $navigation.selection)
        .focused($sidebarHasFocus)
        .frame(width: 224)
        .background(Color.primary.opacity(0.045).ignoresSafeArea())
      Divider()
        .ignoresSafeArea()
      detail
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
    .defaultFocus($sidebarHasFocus, true)
    .tint(Theme.lamp)
    .frame(minWidth: 720, minHeight: 500)
  }

  @ViewBuilder private var detail: some View {
    switch navigation.selection {
    case .routine(let id):
      if let routine = controller.routines.first(where: { $0.id == id }) {
        RoutineEditor(routine: routine, controller: controller) { navigation.selection = nil }
          .id(routine.id)
      } else {
        EmptyDetail()
      }
    case .pomodoro:
      PomodoroSettingsView(controller: controller)
    case .general:
      GeneralSettingsView(controller: controller, actions: actions)
    case nil:
      EmptyDetail()
    }
  }
}

private struct EmptyDetail: View {
  var body: some View {
    VStack(spacing: 6) {
      Text("Pick a routine or a setting on the left")
        .font(.system(size: 13))
        .foregroundStyle(.secondary)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
  }
}

private struct Sidebar: View {
  let controller: TimerController
  @Binding var selection: MainSection?
  @ViewState private var routinePendingDeletion: Routine?

  private var order: [MainSection] {
    controller.routines.map { .routine($0.id) } + [.pomodoro, .general]
  }

  var body: some View {
    VStack(spacing: 0) {
      ScrollView {
        VStack(alignment: .leading, spacing: 2) {
          heading("Routines")
          ForEach(Array(controller.routines.enumerated()), id: \.element.id) { index, routine in
            SidebarRow(isSelected: selection == .routine(routine.id), select: { selection = .routine(routine.id) }) {
              VStack(alignment: .leading, spacing: 5) {
                Text(routine.name.isEmpty ? "Untitled" : routine.name)
                  .lineLimit(1)
                ShapeStrip(blocks: routine.blocks, height: 4, spacing: 1, minimumSegment: 2)
              }
            }
            .contextMenu {
              Button("Move up") { move(index, by: -1) }
                .disabled(index == 0)
              Button("Move down") { move(index, by: 1) }
                .disabled(index == controller.routines.count - 1)
              Divider()
              Button("Delete \(routine.name)…", role: .destructive) { routinePendingDeletion = routine }
            }
          }
          heading("Settings")
            .padding(.top, 14)
          SidebarRow(isSelected: selection == .pomodoro, select: { selection = .pomodoro }) {
            Label("Pomodoro", systemImage: "circle.dashed")
          }
          SidebarRow(isSelected: selection == .general, select: { selection = .general }) {
            Label("Menu bar and system", systemImage: "menubar.rectangle")
          }
        }
        .padding(.horizontal, 10)
        .padding(.top, 8)
      }
      Divider()
      HStack {
        Button {
          addRoutine()
        } label: {
          Label("New routine", systemImage: "plus")
        }
        .buttonStyle(.plain)
        .foregroundStyle(.secondary)
        Spacer()
      }
      .font(.system(size: 12))
      .padding(.horizontal, 16)
      .padding(.vertical, 10)
    }
    .focusable()
    .focusEffectDisabled()
    .onMoveCommand(perform: moveSelection)
    .confirmsDeletion(of: $routinePendingDeletion, perform: delete)
  }

  private func heading(_ title: String) -> some View {
    Text(title)
      .font(.system(size: 11, weight: .semibold))
      .foregroundStyle(.secondary)
      .padding(.horizontal, 10)
      .padding(.bottom, 2)
  }

  private func moveSelection(_ direction: MoveCommandDirection) {
    guard let current = selection.flatMap(order.firstIndex(of:)) else {
      selection = order.first
      return
    }
    switch direction {
    case .up: selection = order[max(current - 1, 0)]
    case .down: selection = order[min(current + 1, order.count - 1)]
    default: break
    }
  }

  private func move(_ index: Int, by offset: Int) {
    let destination = offset < 0 ? index + offset : index + offset + 1
    controller.moveRoutines(fromOffsets: IndexSet(integer: index), toOffset: destination)
  }

  private func addRoutine() {
    var draft = RoutineDraft(Routine(name: "New routine", blocks: []))
    draft.addBlock()
    draft.addBlock()
    draft.addBlock()
    controller.createRoutine(draft.routine)
    selection = .routine(draft.routine.id)
  }

  private func delete(_ routine: Routine) {
    if selection == .routine(routine.id) { selection = nil }
    controller.deleteRoutine(id: routine.id)
  }
}

private struct SidebarRow<Content: View>: View {
  let isSelected: Bool
  let select: () -> Void
  @ViewBuilder let content: Content

  var body: some View {
    Button(action: select) {
      content
        .font(.system(size: 13, weight: isSelected ? .medium : .regular))
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(Color.primary.opacity(isSelected ? 0.09 : 0), in: RoundedRectangle(cornerRadius: 7))
        .overlay(alignment: .leading) {
          if isSelected {
            Capsule()
              .fill(Theme.lamp)
              .frame(width: 3, height: 16)
              .offset(x: -1)
          }
        }
        .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .focusable(false)
    .accessibilityAddTraits(isSelected ? .isSelected : [])
  }
}

extension View {
  func confirmsDeletion(of routine: Binding<Routine?>, perform delete: @escaping (Routine) -> Void) -> some View {
    confirmationDialog(
      "Delete \(routine.wrappedValue?.name ?? "this routine")?",
      isPresented: Binding(get: { routine.wrappedValue != nil }, set: { if !$0 { routine.wrappedValue = nil } }),
      presenting: routine.wrappedValue
    ) { doomed in
      Button("Delete routine", role: .destructive) { delete(doomed) }
    } message: { _ in
      Text("Its history stays. This cannot be undone.")
    }
  }
}

private struct RoutineEditor: View {
  let controller: TimerController
  let onDelete: () -> Void
  @ViewState private var draft: RoutineDraft
  @ViewState private var routinePendingDeletion: Routine?

  init(routine: Routine, controller: TimerController, onDelete: @escaping () -> Void) {
    self.controller = controller
    self.onDelete = onDelete
    _draft = ViewState(initialValue: RoutineDraft(routine))
  }

  var body: some View {
    VStack(spacing: 0) {
      ScrollView {
        VStack(alignment: .leading, spacing: 0) {
          header
          ShapeStrip(blocks: draft.routine.blocks, height: 16, spacing: 3, minimumSegment: 8)
            .padding(.top, 14)
            .animation(.snappy(duration: 0.2), value: draft.routine.blocks)
          Text("Blocks")
            .font(.system(size: 13, weight: .semibold))
            .padding(.top, 26)
            .padding(.bottom, 6)
          blockList
          Button {
            draft.addBlock()
          } label: {
            Label("Add a block", systemImage: "plus")
          }
          .buttonStyle(QuietButtonStyle())
          .padding(.top, 10)
          Text("When it runs")
            .font(.system(size: 13, weight: .semibold))
            .padding(.top, 26)
            .padding(.bottom, 8)
          behavior
        }
        .padding(.horizontal, 28)
        .padding(.top, 24)
        .padding(.bottom, 20)
        .frame(maxWidth: 640, alignment: .leading)
      }
      Divider()
      footer
    }
    .onChange(of: draft.routine) { _, routine in controller.updateRoutine(routine) }
    .confirmsDeletion(of: $routinePendingDeletion) { routine in
      controller.deleteRoutine(id: routine.id)
      onDelete()
    }
  }

  private var header: some View {
    VStack(alignment: .leading, spacing: 4) {
      TextField("Routine name", text: Binding(get: { draft.name }, set: { draft.setName($0) }))
        .textFieldStyle(.plain)
        .font(.system(size: 24, weight: .semibold))
      if let problem = draft.nameProblem {
        FieldProblemText(Self.message(for: problem, in: "The routine"))
      }
      Text(draft.lengthSummary)
        .font(.system(size: 13))
        .foregroundStyle(.secondary)
        .monospacedDigit()
    }
  }

  private var blockList: some View {
    VStack(spacing: 0) {
      ForEach(draft.routine.blocks) { block in
        BlockRow(
          block: block,
          draft: $draft,
          isFirst: draft.routine.blocks.first?.id == block.id,
          isLast: draft.routine.blocks.last?.id == block.id)
        Divider()
      }
      if draft.routine.blocks.isEmpty {
        Text("No blocks yet. A routine needs at least one.")
          .font(.system(size: 12))
          .foregroundStyle(.secondary)
          .padding(.vertical, 10)
          .frame(maxWidth: .infinity, alignment: .leading)
      }
    }
  }

  private var behavior: some View {
    VStack(alignment: .leading, spacing: 12) {
      HStack(spacing: 10) {
        Text("Repeat")
          .frame(width: 84, alignment: .leading)
        RepetitionPicker(repetition: Binding(get: { draft.routine.repetition }, set: { draft.setRepetition($0) }))
      }
      HStack(alignment: .firstTextBaseline, spacing: 10) {
        Text("Next block")
          .frame(width: 84, alignment: .leading)
        VStack(alignment: .leading, spacing: 3) {
          Toggle(
            "Start the next block on its own",
            isOn: Binding(get: { draft.routine.autoAdvance }, set: { draft.setAutoAdvance($0) })
          )
          .toggleStyle(.checkbox)
          Text(
            draft.routine.autoAdvance
              ? "Timac moves on as soon as a block ends."
              : "Timac waits for you at the end of each block."
          )
          .font(.system(size: 11))
          .foregroundStyle(.secondary)
        }
      }
    }
    .font(.system(size: 13))
  }

  private var footer: some View {
    HStack(spacing: 8) {
      Button("Delete routine…") { routinePendingDeletion = draft.routine }
        .buttonStyle(.plain)
        .foregroundStyle(.secondary)
      Spacer()
      Text("Changes save as you make them")
        .foregroundStyle(.tertiary)
      Button("Start now") { controller.startRoutine(draft.routine) }
        .disabled(!draft.routine.isRunnable)
    }
    .font(.system(size: 12))
    .padding(.horizontal, 20)
    .padding(.vertical, 12)
  }

  static func message(for problem: RoutineDraft.FieldProblem, in subject: String) -> String {
    switch problem {
    case .empty: "\(subject) needs a name. Until it has one, the last name is kept."
    case .tooLong: "Names can be up to \(Routine.maximumNameLength) characters."
    case .unreadableDuration: "Type a length like 25m, 1h30m, or 1:30:00."
    }
  }
}

private struct FieldProblemText: View {
  let message: String

  init(_ message: String) { self.message = message }

  var body: some View {
    Label(message, systemImage: "exclamationmark.circle")
      .font(.system(size: 11))
      .foregroundStyle(.orange)
  }
}

private struct BlockRow: View {
  let block: Block
  @Binding var draft: RoutineDraft
  let isFirst: Bool
  let isLast: Bool
  @FocusState private var durationHasFocus: Bool

  private var problem: RoutineDraft.FieldProblem? {
    draft.blockNameProblem(block.id) ?? draft.durationProblem(block.id)
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 2) {
      HStack(spacing: 10) {
        KindBar(kind: block.kind)
        Picker("Kind", selection: Binding(get: { block.kind }, set: { draft.setKind($0, forBlock: block.id) })) {
          Text("Focus").tag(BlockKind.focus)
          Text("Rest").tag(BlockKind.rest)
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .controlSize(.small)
        .tint(Theme.fill(block.kind))
        .frame(width: 104)
        TextField(
          RoutineDraft.defaultName(for: block.kind),
          text: Binding(get: { draft.blockName(block.id) }, set: { draft.setBlockName($0, forBlock: block.id) })
        )
        .textFieldStyle(.plain)
        .font(.system(size: 13, weight: .medium))
        durationField
          .frame(width: 76)
        HStack(spacing: 0) {
          rowButton("Move up", systemImage: "chevron.up") { draft.moveBlock(id: block.id, by: -1) }
            .disabled(isFirst)
          rowButton("Move down", systemImage: "chevron.down") { draft.moveBlock(id: block.id, by: 1) }
            .disabled(isLast)
          rowButton("Remove block", systemImage: "xmark") { draft.removeBlock(id: block.id) }
            .disabled(!draft.canRemoveBlocks)
        }
      }
      if let problem {
        FieldProblemText(RoutineEditor.message(for: problem, in: "The block"))
          .padding(.leading, 129)
      }
    }
    .padding(.vertical, 7)
  }

  private var durationField: some View {
    TextField("25m", text: Binding(get: { draft.duration(block.id) }, set: { draft.setDuration($0, forBlock: block.id) }))
      .textFieldStyle(.plain)
      .multilineTextAlignment(.trailing)
      .font(.system(size: 13).monospacedDigit())
      .padding(.horizontal, 8)
      .frame(height: 24)
      .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 6))
      .overlay {
        RoundedRectangle(cornerRadius: 6)
          .strokeBorder(draft.durationProblem(block.id) == nil ? Color.clear : .orange, lineWidth: 1)
      }
      .focused($durationHasFocus)
      .onSubmit { draft.tidyDuration(forBlock: block.id) }
      .onChange(of: durationHasFocus) { _, focused in if !focused { draft.tidyDuration(forBlock: block.id) } }
      .help("Type a length like 25m, 1h30m, 1.5h, 90s, or 1:30:00")
  }

  private func rowButton(_ label: String, systemImage: String, action: @escaping () -> Void) -> some View {
    Button(action: action) {
      Image(systemName: systemImage)
        .font(.system(size: 10, weight: .semibold))
        .frame(width: 22, height: 22)
        .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .foregroundStyle(.secondary)
    .help(label)
    .accessibilityLabel(label)
  }
}

private struct KindBar: View {
  let kind: BlockKind

  var body: some View {
    Canvas { context, size in
      let rect = CGRect(origin: .zero, size: size)
      KindPaint.fill(Path(roundedRect: rect, cornerRadius: 2), in: rect, kind: kind, emphasis: .full, context: &context)
    }
    .frame(width: 5, height: 24)
    .accessibilityHidden(true)
  }
}

private struct RepetitionPicker: View {
  @Binding var repetition: Routine.Repetition

  private enum Choice: Hashable { case once, times, forever }

  var body: some View {
    HStack(spacing: 10) {
      Picker("Repeat", selection: choice) {
        Text("Once").tag(Choice.once)
        Text("Several times").tag(Choice.times)
        Text("Until I stop").tag(Choice.forever)
      }
      .pickerStyle(.segmented)
      .labelsHidden()
      .fixedSize()
      if case .times(let count) = repetition {
        Stepper(value: Binding(get: { count }, set: { repetition = .times($0) }), in: 2...99) {
          Text("\(count) rounds").monospacedDigit()
        }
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
  let duration: TimeInterval
  let commit: (String) -> Bool
  @ViewState private var text = ""
  @ViewState private var rejected = false
  @FocusState private var isFocused: Bool

  var body: some View {
    TextField("25m", text: $text)
      .textFieldStyle(.plain)
      .multilineTextAlignment(.trailing)
      .font(.system(size: 13).monospacedDigit())
      .padding(.horizontal, 8)
      .frame(height: 24)
      .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 6))
      .overlay {
        RoundedRectangle(cornerRadius: 6)
          .strokeBorder(rejected ? Color.orange : .clear, lineWidth: 1)
      }
      .focused($isFocused)
      .onAppear { text = DurationFormat.compact(duration) }
      .onSubmit(apply)
      .onChange(of: isFocused) { _, focused in if !focused { apply() } }
      .onChange(of: duration) { _, newValue in
        if !isFocused { text = DurationFormat.compact(newValue) }
      }
      .onChange(of: text) { _, _ in rejected = false }
      .help("Type a length like 25m, 1h30m, 1.5h, 90s, or 1:30:00")
  }

  private func apply() {
    if commit(text) {
      rejected = false
    } else {
      rejected = !text.isEmpty && text != DurationFormat.compact(duration)
    }
    if !rejected { text = DurationFormat.compact(duration) }
  }
}

private struct SettingsPage<Content: View>: View {
  let title: String
  let subtitle: String
  @ViewBuilder let content: Content

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 0) {
        Text(title)
          .font(.system(size: 24, weight: .semibold))
        Text(subtitle)
          .font(.system(size: 13))
          .foregroundStyle(.secondary)
          .padding(.top, 4)
        content
          .padding(.top, 20)
      }
      .padding(.horizontal, 28)
      .padding(.vertical, 24)
      .frame(maxWidth: 640, alignment: .leading)
    }
  }
}

private struct SettingRow<Control: View>: View {
  let title: String
  var detail: String?
  @ViewBuilder let control: Control

  var body: some View {
    HStack(alignment: .center, spacing: 12) {
      VStack(alignment: .leading, spacing: 2) {
        Text(title)
          .font(.system(size: 13))
        if let detail {
          Text(detail)
            .font(.system(size: 11))
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
        }
      }
      Spacer(minLength: 12)
      control
    }
    .padding(.vertical, 10)
  }
}

private struct PomodoroSettingsView: View {
  let controller: TimerController

  private var config: PomodoroConfig { controller.settings.pomodoro }

  var body: some View {
    SettingsPage(
      title: "Pomodoro",
      subtitle: "Focus, short break, and a long break after a set number of rounds. Runs until you stop it."
    ) {
      VStack(alignment: .leading, spacing: 0) {
        ShapeStrip(blocks: Routine.pomodoro(config).blocks, height: 16, spacing: 3, minimumSegment: 8)
        Text("One cycle: \(DurationFormat.compact(Routine.pomodoro(config).cycleDuration))")
          .font(.system(size: 11))
          .foregroundStyle(.secondary)
          .monospacedDigit()
          .padding(.top, 6)
          .padding(.bottom, 12)
        Divider()
        SettingRow(title: "Focus") { field(\.focus) }
        Divider()
        SettingRow(title: "Short break") { field(\.shortBreak) }
        Divider()
        SettingRow(title: "Long break") { field(\.longBreak) }
        Divider()
        SettingRow(title: "Long break after", detail: "Focus rounds before the long break.") {
          Stepper(value: binding(\.roundsBeforeLongBreak), in: 1...12) {
            Text("\(config.roundsBeforeLongBreak) rounds").monospacedDigit()
          }
        }
        Text("Changes apply the next time you start a Pomodoro.")
          .font(.system(size: 11))
          .foregroundStyle(.secondary)
          .padding(.top, 14)
      }
    }
  }

  private func field(_ keyPath: WritableKeyPath<PomodoroConfig, TimeInterval>) -> some View {
    DurationField(duration: config[keyPath: keyPath]) { text in
      guard let parsed = DurationFormat.parse(text) else { return false }
      binding(keyPath).wrappedValue = parsed
      return true
    }
    .frame(width: 90)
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
    SettingsPage(title: "Menu bar and system", subtitle: "How Timac shows up while a timer runs.") {
      VStack(alignment: .leading, spacing: 0) {
        MenuBarPreview(settings: controller.settings.menuBar)
          .padding(.bottom, 12)
        Divider()
        SettingRow(title: "Show seconds", detail: "Off shows minutes only, like 1h 59m.") {
          Toggle("Show seconds", isOn: menuBarBinding(\.showsSeconds)).labelsHidden().toggleStyle(.switch)
        }
        Divider()
        SettingRow(title: "Show the block name", detail: "Puts the name of the current block before the time.") {
          Toggle("Show the block name", isOn: menuBarBinding(\.showsBlockName)).labelsHidden().toggleStyle(.switch)
        }
        Divider()
        SettingRow(title: "Open at login", detail: "Start Timac when you log in, so a routine is never far.") {
          Toggle("Open at login", isOn: $launchesAtLogin).labelsHidden().toggleStyle(.switch)
            .onChange(of: launchesAtLogin) { _, wanted in
              guard wanted != actions.isLaunchAtLoginEnabled() else { return }
              actions.setLaunchAtLogin(wanted)
              launchesAtLogin = actions.isLaunchAtLoginEnabled()
            }
        }
        Divider()
        SettingRow(title: "Notifications", detail: notificationDetail) {
          notificationControl
        }
        Divider()
        SettingRow(title: "Focus music", detail: FocusMusicText.detail(for: controller.settings.focusMusic.track)) {
          HStack(spacing: 6) {
            if controller.settings.focusMusic.track != nil {
              Button("Remove") { setTrack(nil) }
            }
            Button("Choose…") {
              if let chosen = actions.chooseAudioFile() { setTrack(chosen) }
            }
          }
        }
        Divider()
        SettingRow(
          title: "Play during focus blocks",
          detail: "Pauses with the timer and during breaks. Silence it for a session from the menu bar."
        ) {
          Toggle("Play during focus blocks", isOn: playsDuringFocus).labelsHidden().toggleStyle(.switch)
            .disabled(controller.settings.focusMusic.track == nil)
        }
      }
    }
    .onAppear { launchesAtLogin = actions.isLaunchAtLoginEnabled() }
    .task { await controller.refreshNotificationAuthorization() }
  }

  private var notificationDetail: String {
    switch controller.notificationAuthorization {
    case .authorized: "A banner at the end of every block."
    case .denied: "Off in System Settings. Timac chimes at the end of each block instead."
    case .notDetermined: "Timac has not asked yet. Until then it chimes at the end of each block."
    }
  }

  @ViewBuilder private var notificationControl: some View {
    switch controller.notificationAuthorization {
    case .authorized:
      Label("On", systemImage: "checkmark.circle.fill")
        .foregroundStyle(.secondary)
    case .notDetermined:
      Button("Allow notifications") {
        Task { await controller.requestNotificationAuthorization() }
      }
    case .denied:
      Button("Open System Settings") { actions.openNotificationSettings() }
    }
  }

  private var playsDuringFocus: Binding<Bool> {
    Binding {
      controller.settings.focusMusic.playsDuringFocus
    } set: { newValue in
      var settings = controller.settings
      settings.focusMusic.playsDuringFocus = newValue
      controller.updateSettings(settings)
    }
  }

  private func setTrack(_ track: URL?) {
    var settings = controller.settings
    settings.focusMusic.track = track
    controller.updateSettings(settings)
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

private struct MenuBarPreview: View {
  let settings: MenuBarSettings

  private static let sampleStart = Date(timeIntervalSinceReferenceDate: 0)

  private var content: MenuBarContent {
    let session = Session.start(.routine(.focusBlock(duration: 2 * 3600, name: "Deep Work")), at: Self.sampleStart)
    let snapshot = session?.snapshot(at: Self.sampleStart + 12 * 60 + 48)
    return MenuBarContent(snapshot: snapshot, settings: settings)
  }

  var body: some View {
    HStack(spacing: 10) {
      Text("Preview")
        .font(.system(size: 11))
        .foregroundStyle(.secondary)
      HStack(spacing: 5) {
        Image(nsImage: MenuBarGlyph.image(for: content))
        Text(content.text ?? "")
          .font(.system(size: NSFont.menuBarFont(ofSize: 0).pointSize).monospacedDigit())
      }
      .padding(.horizontal, 10)
      .frame(height: 24)
      .background(Color.primary.opacity(0.07), in: RoundedRectangle(cornerRadius: 6))
      Spacer()
    }
  }
}

enum FocusMusicText {
  static func detail(for track: URL?, fileExists: (URL) -> Bool = { FileManager.default.fileExists(atPath: $0.path) }) -> String {
    guard let track else { return "Pick an audio file to play while a focus block runs." }
    let name = track.lastPathComponent
    return fileExists(track) ? name : "Cannot find \(name). Choose it again."
  }
}
