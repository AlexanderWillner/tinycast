import SwiftUI

struct BackupSettingsView: View {
    @Environment(AppCore.self) private var core
    @Environment(MainAppLink.self) private var mainApp
    @State private var exportSelection = BackupCategory.all
    @State private var exporting = false
    @State private var exportStatus: Status?

    private enum Status {
        case success(String)
        case failure(String)
    }

    /// Turning it on may ask first, so the switch follows the setting rather than the click.
    private var settingsFileSync: Binding<Bool> {
        Binding(
            get: { core.settings.settingsFileEnabled },
            set: { enabled in
                Task {
                    guard let change = await BackupActions.settingsFileChange(enabling: enabled, core: core)
                    else { return }
                    mainApp.send(.setSettingsFile(change))
                }
            })
    }

    var body: some View {
        Form {
            Section {
                LabeledContent {
                    if exporting {
                        ProgressView().controlSize(.small)
                    } else {
                        Button("Export…") { runExport() }.disabled(exportSelection.isEmpty)
                    }
                } label: {
                    SettingsRowTitle(.backupExport, "Export Backup")
                    Text("The ticked items, as one .larchcast file.")
                }
                BackupCategorySelection(selection: $exportSelection)
                if let exportStatus { statusRow(exportStatus) }
            } header: {
                SettingsSectionHeader(.backupExport)
            }

            Section {
                ForEach(BackupExclusion.allCases, id: \.self) { exclusion in
                    SettingsInfoRow(
                        title: exclusion.title, symbol: exclusion.symbol, tint: exclusion.tint,
                        detail: exclusion.detail)
                }
            } header: {
                SettingsSectionHeader(.backupNotIncluded)
            }

            Section {
                Toggle(isOn: settingsFileSync) {
                    SettingsRowTitle(.backupSettingsFile, "Sync settings file")
                    Text(BackupActions.settingsFilePath)
                }
                if core.settings.settingsFileEnabled {
                    LabeledContent {
                        Button("Show in Finder", action: BackupActions.revealSettingsFile)
                    } label: {
                        Text("Settings changed here are written to the file, and edits to it apply here.")
                            .foregroundStyle(.secondary)
                    }
                }
            } header: {
                SettingsSectionHeader(.backupSettingsFile)
            }
        }
        .formStyle(.grouped)
        .settingsScrollTarget(.backup)
    }

    @ViewBuilder
    private func statusRow(_ status: Status) -> some View {
        switch status {
        case .success(let message):
            Label(message, systemImage: "checkmark.circle.fill")
                .foregroundStyle(.green)
        case .failure(let message):
            Label(message, systemImage: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
        }
    }

    private func runExport() {
        guard !exporting,
            let destination = BackupActions.chooseSaveLocation(named: "Larchcast", type: .larchcastBackup)
        else { return }
        exporting = true
        exportStatus = nil
        let categories = exportSelection
        Task {
            defer { exporting = false }
            do {
                let report = try await mainApp.runBackup(.export(destination, categories))
                exportStatus = .success(report.message)
            } catch is CancellationError {
            } catch {
                exportStatus = .failure(error.localizedDescription)
            }
        }
    }
}
