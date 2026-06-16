import SwiftUI
import AppKit

struct ToolsView: View {
    let section: AppSection
    @State private var lastMessage: String = ""
    @State private var messageVisible = false

    private let columns = [GridItem(.adaptive(minimum: 220), spacing: 16)]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                header
                LazyVGrid(columns: columns, spacing: 16) {
                    ForEach(actions) { action in
                        ToolCard(action: action) { msg in
                            flash(msg)
                        }
                    }
                }
            }
            .padding(.horizontal, 36)
            .padding(.vertical, 28)
            .padding(.top, 32)
        }
        .overlay(alignment: .bottom) {
            if messageVisible {
                Text(lastMessage)
                    .font(.system(size: 13, weight: .medium))
                    .padding(.horizontal, 18).padding(.vertical, 10)
                    .background(.black.opacity(0.7))
                    .foregroundStyle(.white)
                    .clipShape(Capsule())
                    .shadow(color: .black.opacity(0.3), radius: 12, y: 4)
                    .padding(.bottom, 28)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(section.heroTitle)
                .font(.system(size: 34, weight: .bold))
                .foregroundStyle(.white)
            Text("Quick utilities that don't need a scan.")
                .font(.system(size: 14))
                .foregroundStyle(.white.opacity(0.7))
        }
    }

    private func flash(_ message: String) {
        lastMessage = message
        withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) {
            messageVisible = true
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.6) {
            withAnimation(.easeOut(duration: 0.4)) {
                messageVisible = false
            }
        }
    }

    // MARK: Actions

    private var actions: [ToolAction] {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        return [
            ToolAction(
                title: "Empty Trash",
                subtitle: "Permanently remove everything from your Trash.",
                symbol: "trash.fill",
                tint: Color(red: 0.98, green: 0.55, blue: 0.30),
                run: {
                    let result = await Cleaner.shared.emptyHomeTrash()
                    return result.removedCount == 0
                        ? "Trash is already empty."
                        : "Removed \(result.removedCount) item\(result.removedCount == 1 ? "" : "s") from Trash (\(result.displayReclaimed))."
                }
            ),
            ToolAction(
                title: "Open Activity Monitor",
                subtitle: "Inspect CPU, RAM and energy usage live.",
                symbol: "waveform.path.ecg.rectangle.fill",
                tint: Color(red: 0.40, green: 0.85, blue: 0.50),
                run: {
                    NSWorkspace.shared.open(URL(fileURLWithPath: "/System/Applications/Utilities/Activity Monitor.app"))
                    return "Opened Activity Monitor."
                }
            ),
            ToolAction(
                title: "Open Disk Utility",
                subtitle: "Verify or repair disk and partitions.",
                symbol: "externaldrive.fill.badge.checkmark",
                tint: Color(red: 0.45, green: 0.72, blue: 1.00),
                run: {
                    NSWorkspace.shared.open(URL(fileURLWithPath: "/System/Applications/Utilities/Disk Utility.app"))
                    return "Opened Disk Utility."
                }
            ),
            ToolAction(
                title: "Reveal Trash",
                subtitle: "Open the Trash folder in Finder.",
                symbol: "trash",
                tint: Color(red: 0.96, green: 0.42, blue: 0.65),
                run: {
                    NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: "\(home)/.Trash")])
                    return "Trash revealed in Finder."
                }
            ),
            ToolAction(
                title: "Reveal Downloads",
                subtitle: "Open ~/Downloads in Finder.",
                symbol: "arrow.down.circle.fill",
                tint: Color(red: 0.42, green: 0.78, blue: 0.95),
                run: {
                    NSWorkspace.shared.open(URL(fileURLWithPath: "\(home)/Downloads"))
                    return "Downloads folder opened."
                }
            ),
            ToolAction(
                title: "Reveal User Caches",
                subtitle: "Browse ~/Library/Caches manually.",
                symbol: "folder.badge.gearshape",
                tint: Color(red: 0.78, green: 0.50, blue: 0.98),
                run: {
                    NSWorkspace.shared.open(URL(fileURLWithPath: "\(home)/Library/Caches"))
                    return "Caches folder opened."
                }
            ),
            ToolAction(
                title: "Force Quit Menu",
                subtitle: "Bring up the macOS Force Quit dialog.",
                symbol: "xmark.octagon.fill",
                tint: Color(red: 1.00, green: 0.62, blue: 0.30),
                run: {
                    let proc = Process()
                    proc.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
                    proc.arguments = ["-e", "tell application \"System Events\" to keystroke \"escape\" using {command down, option down}"]
                    try? proc.run()
                    return "Force Quit menu requested."
                }
            ),
            ToolAction(
                title: "Open Login Items Settings",
                subtitle: "Configure what launches on login.",
                symbol: "power.circle.fill",
                tint: Color(red: 0.74, green: 0.40, blue: 0.97),
                run: {
                    if let url = URL(string: "x-apple.systempreferences:com.apple.LoginItems-Settings.extension") {
                        NSWorkspace.shared.open(url)
                    }
                    return "Login Items opened in System Settings."
                }
            )
        ]
    }
}

struct ToolAction: Identifiable {
    let id = UUID()
    let title: String
    let subtitle: String
    let symbol: String
    let tint: Color
    /// Returns the toast message to show after the action runs.
    let run: () async -> String
}

private struct ToolCard: View {
    let action: ToolAction
    let onMessage: (String) -> Void
    @State private var hover = false
    @State private var working = false

    var body: some View {
        Button {
            guard !working else { return }
            working = true
            Task {
                let msg = await action.run()
                onMessage(msg)
                working = false
            }
        } label: {
            VStack(alignment: .leading, spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [action.tint.opacity(0.95), action.tint.opacity(0.55)],
                                startPoint: .top, endPoint: .bottom
                            )
                        )
                    if working {
                        ProgressView().controlSize(.small).tint(.white)
                    } else {
                        Image(systemName: action.symbol)
                            .font(.system(size: 20, weight: .bold))
                            .foregroundStyle(.white)
                    }
                }
                .frame(width: 44, height: 44)
                .shadow(color: action.tint.opacity(0.5), radius: 10, y: 3)

                VStack(alignment: .leading, spacing: 4) {
                    Text(action.title)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.white)
                    Text(action.subtitle)
                        .font(.system(size: 12))
                        .foregroundStyle(.white.opacity(0.65))
                        .fixedSize(horizontal: false, vertical: true)
                        .multilineTextAlignment(.leading)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(18)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(hover ? Color.white.opacity(0.10) : Color.white.opacity(0.06))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(Color.white.opacity(hover ? 0.20 : 0.10), lineWidth: 1)
            )
            .shadow(color: .black.opacity(hover ? 0.30 : 0.18), radius: hover ? 16 : 10, y: 5)
            .scaleEffect(hover ? 1.015 : 1)
        }
        .buttonStyle(.plain)
        .animation(.easeInOut(duration: 0.18), value: hover)
        .onHover { hover = $0 }
    }
}
