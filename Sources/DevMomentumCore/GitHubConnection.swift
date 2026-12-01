import Foundation

public enum GitHubConnectionStatus: String, Equatable, Sendable {
    case checkingCredential
    case disconnected
    case credentialStored
    case connected
    case syncing
    case authenticationRequired
    case rateLimited
    case offline
    case connectionUnavailable

    public var title: String {
        switch self {
        case .checkingCredential: return "Checking credential"
        case .disconnected: return "Not connected"
        case .credentialStored: return "Credential stored"
        case .connected: return "Connected"
        case .syncing: return "Syncing"
        case .authenticationRequired: return "Authentication required"
        case .rateLimited: return "Rate limited"
        case .offline: return "Offline"
        case .connectionUnavailable: return "Connection unavailable"
        }
    }

    public var treatsAsConnectedForSync: Bool {
        switch self {
        case .connected, .syncing, .credentialStored, .rateLimited, .offline, .connectionUnavailable:
            return true
        case .checkingCredential, .disconnected, .authenticationRequired:
            return false
        }
    }

    public var showsHealthyDot: Bool {
        self == .connected || self == .syncing
    }
}

public enum GitHubConnection {
    public static func status(
        credentialResolved: Bool,
        credentialPresent: Bool,
        isSyncing: Bool,
        needsReauth: Bool,
        rateLimitReset: Date?,
        lastError: String?,
        lastSuccessAt: Date?,
        now: Date = Date()
    ) -> GitHubConnectionStatus {
        if !credentialResolved { return .checkingCredential }
        if !credentialPresent { return .disconnected }
        if isSyncing { return .syncing }
        if needsReauth { return .authenticationRequired }
        if let reset = rateLimitReset, reset > now { return .rateLimited }
        if let lastError, !lastError.isEmpty {
            if lastError == GitHubError.network.safeSummary {
                return .offline
            }
            if lastSuccessAt == nil {
                return .connectionUnavailable
            }
        }
        if lastSuccessAt != nil { return .connected }
        return .credentialStored
    }
}