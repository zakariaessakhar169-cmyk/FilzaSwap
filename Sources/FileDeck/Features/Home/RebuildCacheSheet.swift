import SwiftUI

/// Home-screen action: Rebuild Icon Cache. Runs the real registration/refresh
/// path on a root profile; reports the limitation honestly on stock.
struct RebuildCacheSheet: View {
    @StateObject private var rebuilder = IconCacheRebuilder.shared
    @ObservedObject private var priv = PrivilegeManager.shared
    @Environment(\.accent) private var accent
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: AppTheme.spacing) {
                    tierCard
                    actionCard
                    if !rebuilder.logLines.isEmpty { logCard }
                }
                .padding()
            }
            .background(AppTheme.background.ignoresSafeArea())
            .navigationTitle("Rebuild Icon Cache")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }

    private var tierCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(priv.tier.label, systemImage: priv.fullyRooted ? "checkmark.shield.fill" : "lock.shield")
                .font(.headline)
            Text(priv.limitationNote).font(.caption).foregroundStyle(AppTheme.secondaryText)
        }
        .glassCard()
    }

    private var actionCard: some View {
        VStack(spacing: 12) {
            if rebuilder.finishedSuccessfully {
                Label("Icon cache rebuild requested.", systemImage: "checkmark.circle.fill")
                    .foregroundStyle(.green)
            }
            if let failure = rebuilder.failureMessage {
                Label(failure, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(AppTheme.destructive).font(.caption)
            }
            Button {
                Task { await rebuilder.rebuild() }
            } label: {
                HStack {
                    if rebuilder.busy { ProgressView().tint(.white) }
                    Text(rebuilder.busy ? "Rebuilding…" : "Run Rebuild Icon Cache")
                }
            }
            .buttonStyle(.borderedProminent).tint(accent)
            .disabled(rebuilder.busy || !rebuilder.canAttempt)

            if !rebuilder.canAttempt {
                Text("Why this is disabled: iOS ships no `uicache` binary to third-party apps, and the system icon-cache directory is outside the sandbox. A jailbreak provides `uicache --all` + `killall SpringBoard`; TrollStore needs the signed root helper.")
                    .font(.caption).foregroundStyle(AppTheme.secondaryText)
            }
        }
        .glassCard()
    }

    private var logCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Activity").font(.headline)
            ForEach(rebuilder.logLines, id: \.self) { line in
                Text(line).font(.system(.caption, design: .monospaced))
                    .foregroundStyle(AppTheme.secondaryText)
            }
        }
        .glassCard()
    }
}
