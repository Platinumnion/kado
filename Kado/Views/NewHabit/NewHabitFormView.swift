import SwiftData
import SwiftUI
import KadoCore

/// Shared creation and editing sheet. All changes stay in the draft until Save.
struct NewHabitFormView: View {
    @Environment(\.appAppearance) private var appAppearance
    @Bindable var model: NewHabitFormModel

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(\.notificationScheduler) private var notificationScheduler
    @Environment(\.dayBoundary) private var dayBoundary
    @Environment(\.calendar) private var calendar

    @FocusState private var nameFocused: Bool
    @FocusState private var emojiFocused: Bool
    @State private var saveTick: Int = 0
    @State private var showingPermissionDeniedAlert = false

    var body: some View {
        NavigationStack {
            Form {
                nameSection
                appearanceSection
                frequencySection
                typeSection
                reminderSection
            }
            .scrollContentBackground(.hidden)
            .background(appAppearance.background.ignoresSafeArea())
            .navigationTitle(model.isEditing
                ? String(localized: "Edit Habit")
                : String(localized: "New Habit"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                        .accessibilityIdentifier(AccessibilityID.NewHabit.cancelButton)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .disabled(!model.isValid)
                        .accessibilityIdentifier(AccessibilityID.NewHabit.saveButton)
                }
            }
            .sensoryFeedback(.success, trigger: saveTick)
            // Focused on appear so a real user starts typing straight
            // away — except under the screenshot run, where the
            // keyboard would cover the half of the form the shot is
            // about. See `UITestSupport.suppressesNameAutoFocus`.
            .onAppear { nameFocused = !UITestSupport.suppressesNameAutoFocus }
            .alert(
                String(localized: "Notifications are disabled"),
                isPresented: $showingPermissionDeniedAlert
            ) {
                Button(String(localized: "Open Settings")) {
                    openNotificationSettings()
                }
                Button(String(localized: "Not now"), role: .cancel) {}
            } message: {
                Text(String(localized: "Enable notifications in Settings to receive this reminder."))
            }
        }
    }

    private var nameSection: some View {
        Section {
            TextField(String(localized: "Habit name"), text: $model.name)
                .focused($nameFocused)
                .submitLabel(.done)
                .accessibilityIdentifier(AccessibilityID.NewHabit.nameField)
            TextField(String(localized: "Habit description (optional)"), text: $model.habitDescription, axis: .vertical)
                .lineLimit(2...5)
                .accessibilityIdentifier(AccessibilityID.NewHabit.descriptionField)
        }
        .listRowBackground(appAppearance.backgroundSecondary)
    }

    private var appearanceSection: some View {
        Section {
            HabitColorPicker(selection: $model.color)
            Picker("Habit icon", selection: $model.iconKind) {
                Text("Symbols").tag(NewHabitFormModel.IconKind.symbol)
                Text("Emoji").tag(NewHabitFormModel.IconKind.emoji)
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier(AccessibilityID.NewHabit.iconKind)
            .onChange(of: model.iconKind) { _, kind in
                nameFocused = false
                emojiFocused = kind == .emoji
            }

            switch model.iconKind {
            case .symbol:
                HabitIconPicker(selection: $model.symbol, tint: model.color)
            case .emoji:
                emojiEditor
            }
        } header: {
            Text("Appearance")
                .foregroundStyle(appAppearance.foregroundSecondary)
        }
        .listRowBackground(appAppearance.backgroundSecondary)
    }

    private var emojiEditor: some View {
        HStack {
            TextField("Enter one emoji", text: $model.emoji)
                .focused($emojiFocused)
                .autocorrectionDisabled()
                .accessibilityLabel("Habit icon")
                .textInputAutocapitalization(.never)
                .submitLabel(.done)
                .accessibilityIdentifier(AccessibilityID.NewHabit.emojiField)
                .frame(minWidth: 52)
            if !model.emoji.isEmpty {
                // Keep the explanation beside the field. The taller emoji
                // keyboard can cover a second line below the focused row.
                if !model.hasValidIcon {
                    Text("Use a single emoji.")
                        .font(.footnote)
                        .foregroundStyle(appAppearance.foregroundSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .layoutPriority(1)
                        .accessibilityIdentifier(AccessibilityID.NewHabit.emojiError)
                        .onAppear {
                            AccessibilityNotification.Announcement(String(localized: "Use a single emoji.")).post()
                        }
                }
                Button {
                    model.emoji = ""
                    emojiFocused = true
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                        .frame(minWidth: 44, minHeight: 44)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear emoji")
                .accessibilityIdentifier(AccessibilityID.NewHabit.clearEmoji)
            }
        }
    }

    private var frequencySection: some View {
        Section {
            Picker(String(localized: "Repeats"), selection: $model.frequencyKind) {
                Text("Every day").tag(NewHabitFormModel.FrequencyKind.daily)
                Text("A few times a week").tag(NewHabitFormModel.FrequencyKind.daysPerWeek)
                Text("Specific days").tag(NewHabitFormModel.FrequencyKind.specificDays)
                Text("Every N days").tag(NewHabitFormModel.FrequencyKind.everyNDays)
            }

            switch model.frequencyKind {
            case .daily:
                EmptyView()
            case .daysPerWeek:
                Stepper(
                    String(localized: "\(model.daysPerWeek) days per week"),
                    value: $model.daysPerWeek,
                    in: 1...7
                )
            case .specificDays:
                WeekdayPicker(selection: $model.specificDays)
                    .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
            case .everyNDays:
                Stepper(
                    String(localized: "Every \(model.everyNDays) days"),
                    value: $model.everyNDays,
                    in: 1...60
                )
            }
        } header: {
            Text("Frequency")
                .foregroundStyle(appAppearance.foregroundSecondary)
        }
        .listRowBackground(appAppearance.backgroundSecondary)
    }

    private var typeSection: some View {
        Section {
            Picker(String(localized: "How is it measured?"), selection: $model.typeKind) {
                Text("Yes / no").tag(NewHabitFormModel.HabitTypeKind.binary)
                Text("Counter").tag(NewHabitFormModel.HabitTypeKind.counter)
                Text("Timer").tag(NewHabitFormModel.HabitTypeKind.timer)
                Text("Avoid").tag(NewHabitFormModel.HabitTypeKind.negative)
            }

            switch model.typeKind {
            case .binary, .negative:
                EmptyView()
            case .counter:
                Stepper(
                    String(localized: "Target: \(Int(model.counterTarget))"),
                    value: $model.counterTarget,
                    in: 1...999,
                    step: 1
                )
            case .timer:
                Stepper(
                    String(localized: "Target: \(model.timerTargetMinutes) min"),
                    value: $model.timerTargetMinutes,
                    in: 1...240
                )
            }
        } header: {
            Text("Type")
                .foregroundStyle(appAppearance.foregroundSecondary)
        }
        .listRowBackground(appAppearance.backgroundSecondary)
    }

    private var reminderSection: some View {
        Section {
            Toggle(String(localized: "Remind me"), isOn: $model.remindersEnabled)
            if model.remindersEnabled {
                DatePicker(
                    String(localized: "Time"),
                    selection: $model.reminderTime,
                    displayedComponents: .hourAndMinute
                )
            }
        } header: {
            Text("Reminder")
                .foregroundStyle(appAppearance.foregroundSecondary)
        } footer: {
            if model.remindersEnabled {
                Text(String(localized: "Fires on \(frequencyFooter)"))
                    .foregroundStyle(appAppearance.foregroundSecondary)
            }
        }
        .listRowBackground(appAppearance.backgroundSecondary)
    }

    private var frequencyFooter: String {
        switch model.frequency {
        case .daily:
            return String(localized: "every day")
        case .daysPerWeek(let n):
            return String(localized: "\(n) days each week")
        case .specificDays(let days):
            let ordered = Weekday.week(startingOn: calendar.firstWeekday)
            return ordered.filter(days.contains).map(\.localizedMedium).joined(separator: " · ")
        case .everyNDays(let n):
            return String(localized: "every \(n) days")
        }
    }

    private func save() {
        guard model.isValid else { return }
        Task {
            if model.remindersEnabled {
                let status = await notificationScheduler.requestAuthorizationIfNeeded()
                if status == .denied {
                    showingPermissionDeniedAlert = true
                    return
                }
            }
            guard model.isValid else { return }
            model.save(in: modelContext, createdAt: dayBoundary.loggingInstant(for: .now))
            saveTick += 1
            dismiss()
        }
    }

    private func openNotificationSettings() {
        guard let url = URL(string: UIApplication.openNotificationSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }
}

#Preview("Default") {
    NewHabitFormView(model: NewHabitFormModel())
        .modelContainer(PreviewContainer.emptyContainer())
}

#Preview("Pre-filled counter") {
    let model = NewHabitFormModel()
    model.name = "Drink water"
    model.typeKind = .counter
    model.counterTarget = 8
    return NewHabitFormView(model: model)
        .modelContainer(PreviewContainer.emptyContainer())
}

#Preview("Pre-filled specific days") {
    let model = NewHabitFormModel()
    model.name = "Gym"
    model.habitDescription = "Warm up, then light weights.\nFocus on form."
    model.frequencyKind = .specificDays
    model.specificDays = [.monday, .wednesday, .friday]
    return NewHabitFormView(model: model)
        .modelContainer(PreviewContainer.emptyContainer())
}

#Preview("Reminder on") {
    let model = NewHabitFormModel()
    model.name = "Meditate"
    model.remindersEnabled = true
    model.reminderTime = Calendar.current.date(bySettingHour: 7, minute: 15, second: 0, of: .now)!
    return NewHabitFormView(model: model)
        .modelContainer(PreviewContainer.emptyContainer())
}

#Preview("Emoji • Dark • XXXL") {
    let model = NewHabitFormModel()
    model.name = "Study"
    model.iconKind = .emoji
    model.emoji = "👩🏽‍💻"
    return NewHabitFormView(model: model)
        .modelContainer(PreviewContainer.emptyContainer())
        .preferredColorScheme(.dark)
        .dynamicTypeSize(.xxxLarge)
}

#Preview("Dark") {
    let model = NewHabitFormModel()
    model.name = "Gym"
    model.habitDescription = "Warm up, then light weights.\nFocus on form."
    model.frequencyKind = .specificDays
    model.specificDays = [.monday, .wednesday, .friday]
    return NewHabitFormView(model: model)
        .modelContainer(PreviewContainer.emptyContainer())
        .preferredColorScheme(.dark)
}
