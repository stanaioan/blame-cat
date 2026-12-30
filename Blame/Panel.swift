import ServiceManagement
import SwiftUI

/// What opens with a click on her eyes in the menu bar. Always dark.
struct Panel: View {
    let cat: CatWindow
    let projects: ProjectsFolder
    let login: LoginItem
    @Environment(\.dismiss) private var dismiss
    /// When the panel was opened. A closed panel is only hidden, so without this it would show an old time.
    @State private var opened = Date.now

    var body: some View {
        VStack(spacing: 0) {
            Pixels(rows: CatPicture.face(isAsleep: cat.isAsleep), size: 8)
                .frame(maxWidth: .infinity)
                .frame(height: 112)
                .background(LinearGradient(colors: [Color(hex: 0x24242F), .panel], startPoint: .top, endPoint: .bottom))
            card
            VStack(alignment: .leading, spacing: 14) {
                if let reason = cat.reason { Text(reason).foregroundStyle(Color.lessText) }
                folderRow
                loginRows
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            Rectangle().fill(Color(hex: 0x24242D)).frame(height: 1)
            footer
            #if DEBUG
            testButtons
            #endif
        }
        .font(.system(size: 13))
        .foregroundStyle(Color.text)
        .frame(width: 272)
        .background(Color.panel)
        .environment(\.colorScheme, .dark)
        .preferredColorScheme(.dark)
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didBecomeKeyNotification)) { _ in opened = .now }
    }

    /// The last commit, and what she thinks of it.
    private var card: some View {
        HStack(spacing: 0) {
            if let commit = cat.judged {
                VStack(alignment: .leading, spacing: 3) {
                    // Two texts, so that the last quote is still there when the message is cut.
                    HStack(spacing: 0) {
                        Text("“" + commit.message)
                        Text("”").layoutPriority(1)
                    }
                    .font(.system(size: 14, weight: .bold))
                    Text("\(commit.verdict.words) · \(Self.ago(commit.written, now: opened.timeIntervalSince1970))")
                        .font(.system(size: 12))
                        .foregroundStyle(Color.lessText)
                }
                .lineLimit(1)
                .accessibilityElement(children: .combine)
                Spacer(minLength: 12)
                Pixels(rows: CatPicture.gift(for: commit.verdict), size: 3)
            } else {
                Text("Nothing to judge yet.").foregroundStyle(Color.lessText)
                Spacer(minLength: 0)
            }
        }
        .padding(.horizontal, 13)
        .frame(height: 57)
        .background(Color(hex: 0x1C1C24), in: RoundedRectangle(cornerRadius: 11))
        .padding(.horizontal, 12)
    }

    private var folderRow: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 2) {
                if projects.isWatching {
                    Text("Watching")
                    Text(projects.title)
                        .font(.system(size: 12))
                        .foregroundStyle(Color.lessText)
                } else {
                    Text(projects.title)
                }
            }
            .lineLimit(1)
            .truncationMode(.middle)
            Spacer(minLength: 12)
            Button(projects.isWatching ? "Change…" : "Choose…") {
                // Closed in any other way, the panel would need two clicks to open again.
                dismiss()
                projects.choose()
            }
            .buttonStyle(PanelButton(isMain: !projects.isWatching))
        }
    }

    /// The switch, and under it what macOS still needs or what went wrong.
    @ViewBuilder private var loginRows: some View {
        Toggle("Open at login", isOn: Binding { login.isOn } set: { login.turn(on: $0) })
            .toggleStyle(YellowSwitch())
        if login.needsApproval {
            Button("Allow in System Settings…") { SMAppService.openSystemSettingsLoginItems() }
                .buttonStyle(PanelButton())
        }
        if let problem = login.problem {
            Text(problem)
                .font(.system(size: 12))
                .foregroundStyle(Color.lessText)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var footer: some View {
        HStack {
            Text("Blame \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")")
            Spacer()
            Button("Quit") { NSApp.terminate(nil) }
                .buttonStyle(.plain)
                .keyboardShortcut("q")
        }
        .font(.system(size: 12))
        .foregroundStyle(Color.lessText)
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    #if DEBUG
    private var testButtons: some View {
        Grid(horizontalSpacing: 4, verticalSpacing: 4) {
            GridRow {
                Button("Sleep now") { cat.lastCommit = 0 }
                Button("Wake up") { cat.lastCommit = Date.now.timeIntervalSince1970 }
                Button("First start") {
                    dismiss()
                    projects.showFirstStart()
                }
            }
            GridRow {
                Button("Fat fish") { cat.react(to: .fat) }
                Button("Small fish") { cat.react(to: .small) }
                Button("Bone") { cat.react(to: .lazy) }
            }
        }
        .controlSize(.mini)
        .padding(.bottom, 12)
    }
    #endif

    /// How long ago this was, both in seconds since 1970.
    static func ago(_ written: Double, now: Double) -> String {
        let minutes = Int((now - written).rounded()) / 60
        return switch minutes {
        case ..<1: "just now"
        case ..<60: "\(minutes) min ago"
        case ..<(24 * 60): "\(minutes / 60)h ago"
        default: "\(minutes / (24 * 60))d ago"
        }
    }
}

private extension Verdict {
    /// What she says about it.
    var words: String {
        switch self {
        case .fat: "Purrfect."
        case .small: "Acceptable."
        case .lazy: "Really?"
        }
    }
}

/// A picture made of letters, with this many points for each of them.
private struct Pixels: View {
    let rows: [[Unicode.Scalar]]
    let size: Double

    var body: some View {
        Image(decorative: CatPicture.image(rows), scale: 1)
            .interpolation(.none)
            .resizable()
            .frame(width: size * Double(rows[0].count), height: size * Double(rows.count))
    }
}

private struct PanelButton: ButtonStyle {
    var isMain = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(isMain ? Color.panel : .text)
            .padding(.horizontal, 10)
            .frame(height: 24)
            .background(isMain ? Color.yellowEyes : Color(hex: 0x2C2C37), in: RoundedRectangle(cornerRadius: 6))
            .opacity(configuration.isPressed ? 0.6 : 1)
    }
}

private struct YellowSwitch: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack {
            configuration.label
            Spacer()
            Button { configuration.isOn.toggle() } label: {
                Capsule()
                    .fill(configuration.isOn ? Color.yellowEyes : Color(hex: 0x3A3A46))
                    .frame(width: 32, height: 18)
                    .overlay(alignment: configuration.isOn ? .trailing : .leading) {
                        Circle().fill(configuration.isOn ? Color.panel : .text).padding(2)
                    }
            }
            .buttonStyle(.plain)
        }
        // VoiceOver sees a normal switch.
        .accessibilityRepresentation {
            Toggle(isOn: configuration.$isOn) { configuration.label }
        }
    }
}

private extension Color {
    static let panel = Color(hex: 0x0D0D12)
    static let text = Color(hex: 0xF5F5F2)
    static let lessText = Color(hex: 0xA9A9B0)
    /// "Y" in CatPicture.
    static let yellowEyes = Color(hex: 0xFCCE3E)

    init(hex: Int) {
        self.init(red: Double(hex >> 16) / 255, green: Double(hex >> 8 & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }
}
