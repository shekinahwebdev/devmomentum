import Foundation

public struct RetryPolicy: Sendable, Equatable {
    public var maxAttempts: Int

    public init(maxAttempts: Int = 3) {
        self.maxAttempts = max(1, maxAttempts)
    }

    public func shouldRetry(_ error: GitHubError, attempt: Int) -> Bool {
        guard attempt < maxAttempts else { return false }
        switch error {
        case .network, .httpStatus(500), .httpStatus(502), .httpStatus(503), .httpStatus(504):
            return true
        case .unauthorized, .insufficientPermissions, .organizationRestricted, .rateLimited, .graphQL, .decoding, .cancelled, .httpStatus:
            return false
        }
    }

    /// Delay after a failed attempt. Attempt 1 waits 1 second, then 2, then 4, capped at 4.
    public func delay(afterFailedAttempt attempt: Int) -> Duration {
        let exponent = max(0, attempt - 1)
        let seconds = min(pow(2.0, Double(exponent)), 4)
        return .seconds(seconds)
    }
}

public enum SyncSchedule {
    /// The next time a sync is allowed. A date at or before `now` means it is due.
    public static func nextSync(
        now: Date,
        lastSuccess: Date?,
        lastAttempt: Date?,
        consecutiveFailures: Int,
        interval: TimeInterval,
        rateLimitReset: Date?,
        needsReauth: Bool = false
    ) -> Date {
        if needsReauth, let lastAttempt {
            return lastAttempt.addingTimeInterval(60 * 60)
        }
        if let rateLimitReset, rateLimitReset > now {
            return rateLimitReset
        }
        let failed = lastAttempt != nil && (lastSuccess == nil || lastSuccess! < lastAttempt!)
        if failed, let lastAttempt {
            let step = min(max(consecutiveFailures, 1), 4)
            let backoff = min(60.0 * pow(2.0, Double(step - 1)), 15 * 60)
            return lastAttempt.addingTimeInterval(backoff)
        }
        if let lastSuccess {
            return lastSuccess.addingTimeInterval(interval)
        }
        return now
    }

    public static func allowsRequest(now: Date, rateLimitReset: Date?) -> Bool {
        guard let rateLimitReset else { return true }
        return now >= rateLimitReset
    }
}
