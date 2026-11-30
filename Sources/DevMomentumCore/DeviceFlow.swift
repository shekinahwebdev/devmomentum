import Foundation

public struct DeviceAuthorization: Equatable, Sendable {
    public var deviceCode: String
    public var userCode: String
    public var verificationURI: URL
    public var expiresAt: Date
    public var interval: Int

    public init(deviceCode: String, userCode: String, verificationURI: URL, expiresAt: Date, interval: Int) {
        self.deviceCode = deviceCode
        self.userCode = userCode
        self.verificationURI = verificationURI
        self.expiresAt = expiresAt
        self.interval = interval
    }
}

public enum DevicePoll: Equatable, Sendable {
    case pending
    case slowDown(interval: Int)
    case approved(token: String)
    case expired
    case denied
    case rejectedClient
    case deviceFlowDisabled
    case failed
}

public struct AppExtras: Codable, Equatable, Sendable {
    public var oauthClientID: String
    public var appearance: String
    public var authMethod: String

    public init(oauthClientID: String = "", appearance: String = "system", authMethod: String = "none") {
        self.oauthClientID = oauthClientID
        self.appearance = appearance
        self.authMethod = authMethod
    }

    public static let empty = AppExtras()
}

public struct SavedRepository: Codable, Equatable, Sendable, Identifiable {
    public var path: String
    public var projectID: UUID?
    public var trackID: UUID?
    public var id: String { path }

    public init(path: String, projectID: UUID? = nil, trackID: UUID? = nil) {
        self.path = path
        self.projectID = projectID
        self.trackID = trackID
    }
}

public enum OAuthScope {
    public static let publicRead = "read:user"
    public static let privateRepositories = "read:user repo"

    public static func requested(includePrivate: Bool) -> String {
        includePrivate ? privateRepositories : publicRead
    }

    public static let privateAccessExplanation = "GitHub has no read-only OAuth scope for private repositories. Choosing private access requests the repo scope, which can also change repositories. DevMomentum will still send only read requests. A fine-grained personal access token can be limited to read-only on the repositories you choose."
}

public enum DeviceFlow {
    public static let minimumInterval = 5

    public static func parseAuthorization(_ data: Data, now: Date) throws -> DeviceAuthorization {
        let box = try JSONDecoder().decode(DeviceCodeBox.self, from: data)
        guard !box.device_code.isEmpty, !box.user_code.isEmpty else { throw GitHubError.decoding }
        let uri = URL(string: box.verification_uri) ?? URL(string: "https://github.com/login/device")!
        let interval = max(minimumInterval, box.interval ?? minimumInterval)
        return DeviceAuthorization(
            deviceCode: box.device_code,
            userCode: box.user_code,
            verificationURI: uri,
            expiresAt: now.addingTimeInterval(TimeInterval(box.expires_in ?? 900)),
            interval: interval
        )
    }

    public static func parsePoll(_ data: Data, currentInterval: Int) -> DevicePoll {
        guard let box = try? JSONDecoder().decode(PollBox.self, from: data) else { return .failed }
        if let token = box.access_token, !token.isEmpty {
            return .approved(token: token)
        }
        switch box.error {
        case "authorization_pending":
            return .pending
        case "slow_down":
            let announced = box.interval ?? (currentInterval + 5)
            return .slowDown(interval: max(currentInterval + 5, announced, minimumInterval))
        case "expired_token", "token_expired":
            return .expired
        case "access_denied":
            return .denied
        case "incorrect_client_credentials", "incorrect_device_code":
            return .rejectedClient
        case "device_flow_disabled":
            return .deviceFlowDisabled
        default:
            return box.error == nil ? .failed : .failed
        }
    }

    public static func safePollMessage(_ poll: DevicePoll) -> String {
        switch poll {
        case .pending: return "Waiting for authorization in the browser."
        case .slowDown: return "GitHub asked DevMomentum to wait longer between checks."
        case .approved: return "GitHub authorized this Mac."
        case .expired: return "The device code expired. Start the connection again."
        case .denied: return "Authorization was cancelled on GitHub."
        case .rejectedClient: return "GitHub did not accept the client ID. Check the OAuth app settings. No client secret is required."
        case .deviceFlowDisabled: return "Device flow is turned off for this OAuth app. Enable it in the app settings, then try again."
        case .failed: return "GitHub did not complete device authorization."
        }
    }
}

private struct DeviceCodeBox: Decodable {
    var device_code: String
    var user_code: String
    var verification_uri: String
    var expires_in: Int?
    var interval: Int?
}

private struct PollBox: Decodable {
    var access_token: String?
    var error: String?
    var interval: Int?
}
