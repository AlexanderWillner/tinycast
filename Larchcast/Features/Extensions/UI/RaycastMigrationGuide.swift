// Modified for the Larchcast fork on 2026-12-19.
// Larchcast modifications Copyright (C) 2026 Larchcast contributors.
// Based on Tinycast, Copyright (C) 2026 Abue Ammar, AGPL-3.0-or-later.
import SwiftUI

struct RaycastMigrationGuide: View {
    @State private var expanded = false
    private static let title = String(localized: "Migrate to Larchcast")

    var body: some View {
        Section {
            DisclosureGroup(isExpanded: $expanded) {
                VStack(alignment: .leading, spacing: Theme.Spacing.md) {
                    Text(
                        "Automatic first-launch migration brings over Tinycast, Raycast, Alfred and Pipcast data, and you can run it again in Settings."
                    )
                    Text(
                        "A .rayconfig export asks once for its passphrase; everything else needs no input."
                    )
                    Text(
                        "macOS permissions and Keychain secrets cannot cross bundle IDs, so grant them once in Larchcast."
                    )
                    .foregroundStyle(.secondary)
                    Text(
                        "Import a Raycast export under Import and built Raycast extensions under Extensions."
                    )
                    Text("Larchcast backups don’t include extension data.")
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
            } label: {
                SettingsRowTitle(.extensionsExtensions, verbatim: Self.title)
                    .fontWeight(.semibold)
            }
        }
    }
}
