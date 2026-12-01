import SwiftUI
import AppKit
import DevMomentumCore

struct GitHubConnectPanel: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dmColors) private var colors
    @State private var clientID = ""
    @State private var includePrivate = false
    @State private var showToken = false
    @State private var token = ""
    @State private var busy = false
    @State private var tokenError: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(connectionSummary)
                .foregroundStyle(colors.textSecondary)
            if !model.tokenConnected {
                BrandSymbol(height: 36)
                Text("Connect with GitHub")
                    .font(.headline)
                Text("Recommended. DevMomentum uses GitHub’s device flow. You approve a code in the browser. The app stores the resulting token in the Keychain and does not use a client secret.")
                    .font(.subheadline)
                    .foregroundStyle(colors.textSecondary)
                TextField("OAuth client ID", text: clientIDBinding)
                    .textFieldStyle(.roundedBorder)
                Text("Register an OAuth app, set the callback URL to https://github.com/login/device, and enable Device Flow. Paste only the client ID.")
                    .font(.caption)
                    .foregroundStyle(colors.textSecondary)
                Toggle("Include private repositories", isOn: $includePrivate)
                Text(OAuthScope.privateAccessExplanation)
                    .font(.caption)
                    .foregroundStyle(colors.textSecondary)
                DMPrimaryButton(title: "Connect with GitHub") { model.beginDeviceFlow(includePrivate: includePrivate) }
                deviceStatus
                DMSecondaryButton(title: showToken ? "Hide personal access token" : "Connect using a personal access token") {
                    showToken.toggle()
                }
                if showToken {
                    SecureField("Fine-grained token", text: $token).textFieldStyle(.roundedBorder)
                    Text("A fine-grained token can be Contents: Read-only for selected repositories. That is narrower than the OAuth repo scope. DevMomentum still sends only read requests.")
                        .font(.caption)
                        .foregroundStyle(colors.textSecondary)
                    if let tokenError { DMBanner(tone: .critical, text: tokenError) }
                    DMSecondaryButton(title: busy ? "Checking…" : "Save token") {
                        Task { await saveToken() }
                    }
                    .disabled(busy)
                }
            }
        }
        .onAppear { clientID = model.extras.oauthClientID }
    }

    @ViewBuilder
    private var deviceStatus: some View {
        switch model.devicePhase {
        case .idle:
            EmptyView()
        case .waiting(let code, let page, let status):
            VStack(alignment: .leading, spacing: 8) {
                Text(code).font(.title2.monospaced())
                Text(status).font(.subheadline).foregroundStyle(colors.textSecondary)
                HStack {
                    DMSecondaryButton(title: "Copy code") { copy(code) }
                    DMSecondaryButton(title: "Open GitHub") { NSWorkspace.shared.open(page) }
                    DMSecondaryButton(title: "Cancel") { model.cancelDeviceFlow() }
                }
            }
        case .failed(let message):
            VStack(alignment: .leading, spacing: 8) {
                DMBanner(tone: .critical, text: message)
                DMSecondaryButton(title: "Dismiss") { model.cancelDeviceFlow() }
            }
        }
    }

    private var connectionSummary: String {
        let login = model.profile.map { " as \($0.login)" } ?? ""
        switch model.githubConnectionStatus {
        case .connected, .syncing:
            return "\(model.connectionStatus)\(login). \(methodLabel). \(model.lastSyncText)."
        case .authenticationRequired:
            return "Credential stored\(login), but GitHub requires re-authentication. \(model.lastSyncText). Cached contributions stay on this Mac."
        case .disconnected:
            return "Not connected."
        default:
            return "\(model.connectionStatus)\(login). \(model.lastSyncText)."
        }
    }

    private var methodLabel: String {
        switch model.extras.authMethod {
        case "oauth": return "Signed in with GitHub"
        case "pat": return "Using a personal access token"
        default: return "Credential stored in the Keychain"
        }
    }

    private var clientIDBinding: Binding<String> {
        Binding(
            get: { clientID },
            set: { newValue in
                clientID = newValue
                model.extras.oauthClientID = newValue.trimmingCharacters(in: .whitespacesAndNewlines)
                model.saveExtras()
            }
        )
    }

    private func copy(_ code: String) {
        guard code != "Requesting…" else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(code, forType: .string)
    }

    private func saveToken() async {
        busy = true
        defer { busy = false }
        do {
            try await model.connect(token: token)
            token = ""
            model.extras.authMethod = "pat"
            model.saveExtras()
            tokenError = nil
        } catch {
            tokenError = error.localizedDescription
        }
    }
}
