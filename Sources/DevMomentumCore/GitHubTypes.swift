import Foundation

public enum ContributionLevel: String, Codable, Sendable {
    case none = "NONE"
    case firstQuartile = "FIRST_QUARTILE"
    case secondQuartile = "SECOND_QUARTILE"
    case thirdQuartile = "THIRD_QUARTILE"
    case fourthQuartile = "FOURTH_QUARTILE"
}

public struct GitHubProfile: Equatable, Sendable {
    public var login: String
    public var name: String?
    public var avatarURL: URL?

    public init(login: String, name: String?, avatarURL: URL?) {
        self.login = login
        self.name = name
        self.avatarURL = avatarURL
    }

    public var displayName: String {
        if let name, !name.isEmpty { return name }
        return login
    }
}

public struct ContributionDay: Equatable, Sendable, Identifiable {
    public var date: DateKey
    public var count: Int
    public var level: ContributionLevel
    public var colorHex: String

    public var id: String { date.raw }

    public init(date: DateKey, count: Int, level: ContributionLevel, colorHex: String) {
        self.date = date
        self.count = count
        self.level = level
        self.colorHex = colorHex
    }
}

public struct ContributionCollection: Equatable, Sendable {
    public var totalContributions: Int
    public var commitContributions: Int
    public var issueContributions: Int
    public var pullRequestContributions: Int
    public var reviewContributions: Int
    public var repositoryContributions: Int
    public var restrictedCount: Int
    public var hasAnyRestrictedContributions: Bool
    public var days: [ContributionDay]

    public init(
        totalContributions: Int,
        commitContributions: Int,
        issueContributions: Int,
        pullRequestContributions: Int,
        reviewContributions: Int,
        repositoryContributions: Int,
        restrictedCount: Int,
        hasAnyRestrictedContributions: Bool,
        days: [ContributionDay]
    ) {
        self.totalContributions = totalContributions
        self.commitContributions = commitContributions
        self.issueContributions = issueContributions
        self.pullRequestContributions = pullRequestContributions
        self.reviewContributions = reviewContributions
        self.repositoryContributions = repositoryContributions
        self.restrictedCount = restrictedCount
        self.hasAnyRestrictedContributions = hasAnyRestrictedContributions
        self.days = days
    }
}

public enum ActivityKind: String, Codable, Sendable {
    case commits
    case pullRequest
    case issue
    case review
}

public enum DetailSource: String, Codable, Sendable {
    case unavailable
    case issueTitle
    case pullRequestTitle
    case review
    case defaultBranchCommit
}

public struct ActivityEvent: Equatable, Sendable, Identifiable {
    public var id: String
    public var occurredAt: Date
    public var kind: ActivityKind
    public var repositoryName: String
    public var isPrivate: Bool
    public var isRestricted: Bool
    public var detail: String?
    public var detailSource: DetailSource
    public var commitCount: Int

    public init(
        id: String,
        occurredAt: Date,
        kind: ActivityKind,
        repositoryName: String,
        isPrivate: Bool,
        isRestricted: Bool,
        detail: String?,
        detailSource: DetailSource,
        commitCount: Int
    ) {
        self.id = id
        self.occurredAt = occurredAt
        self.kind = kind
        self.repositoryName = repositoryName
        self.isPrivate = isPrivate
        self.isRestricted = isRestricted
        self.detail = detail
        self.detailSource = detailSource
        self.commitCount = commitCount
    }
}

public struct RateLimitInfo: Equatable, Sendable {
    public var remaining: Int
    public var limit: Int
    public var cost: Int
    public var resetAt: Date

    public init(remaining: Int, limit: Int, cost: Int, resetAt: Date) {
        self.remaining = remaining
        self.limit = limit
        self.cost = cost
        self.resetAt = resetAt
    }
}

public struct GitHubSnapshot: Equatable, Sendable {
    public var profile: GitHubProfile
    public var year: ContributionCollection
    public var previousYear: ContributionCollection?
    public var today: ContributionCollection
    public var activities: [ActivityEvent]
    public var rateLimit: RateLimitInfo?
    public var sawPrivateRepository: Bool

    public init(
        profile: GitHubProfile,
        year: ContributionCollection,
        today: ContributionCollection,
        activities: [ActivityEvent],
        rateLimit: RateLimitInfo?,
        sawPrivateRepository: Bool,
        previousYear: ContributionCollection? = nil
    ) {
        self.profile = profile
        self.year = year
        self.previousYear = previousYear
        self.today = today
        self.activities = activities
        self.rateLimit = rateLimit
        self.sawPrivateRepository = sawPrivateRepository
    }

    public func applyingCommitMessages(_ messages: [String: String]) -> GitHubSnapshot {
        var copy = self
        var used: Set<String> = []
        copy.activities = activities.map { event in
            guard event.kind == .commits,
                  event.detail == nil,
                  !event.isRestricted,
                  !used.contains(event.repositoryName),
                  let message = messages[event.repositoryName],
                  !message.isEmpty else {
                return event
            }
            used.insert(event.repositoryName)
            var updated = event
            updated.detail = message
            updated.detailSource = .defaultBranchCommit
            return updated
        }
        return copy
    }
}

public enum GitHubError: Error, Equatable, Sendable {
    case unauthorized
    case insufficientPermissions
    case organizationRestricted
    case rateLimited(resetAt: Date?, remaining: Int?)
    case httpStatus(Int)
    case graphQL
    case network
    case decoding
    case cancelled

    public var safeSummary: String {
        switch self {
        case .unauthorized:
            return "GitHub rejected this credential. It is missing, expired, revoked, or mistyped."
        case .insufficientPermissions:
            return "GitHub accepted the credential, but it does not have permission for that data."
        case .organizationRestricted:
            return "An organization policy blocked the request. GitHub did not report the credential as invalid."
        case .rateLimited:
            return "GitHub rate limit reached. DevMomentum will wait before trying again. Cached activity is unchanged."
        case .httpStatus:
            return "GitHub returned an unexpected response. Cached activity is unchanged."
        case .graphQL:
            return "GitHub could not complete the contribution query. Cached activity is unchanged."
        case .network:
            return "The network request failed. Cached activity is unchanged."
        case .decoding:
            return "GitHub returned data DevMomentum could not read. Cached activity is unchanged."
        case .cancelled:
            return "The sync was cancelled. Cached activity is unchanged."
        }
    }
}

public struct GitHubRepository: Equatable, Sendable, Identifiable {
    public var id: Int
    public var fullName: String
    public var summary: String
    public var language: String
    public var isPrivate: Bool
    public var htmlURL: String
    public var created: String
    public var updated: String
    public var pushed: String

    public init(id: Int, fullName: String, summary: String, language: String, isPrivate: Bool, htmlURL: String, created: String, updated: String, pushed: String) {
        self.id = id
        self.fullName = fullName
        self.summary = summary
        self.language = language
        self.isPrivate = isPrivate
        self.htmlURL = htmlURL
        self.created = created
        self.updated = updated
        self.pushed = pushed
    }
}

public struct RepositoryCatalogPage: Equatable, Sendable {
    public var repositories: [GitHubRepository]
    public var nextPage: Int?
    public var remaining: Int?
    public var resetAt: Date?

    public init(repositories: [GitHubRepository], nextPage: Int?, remaining: Int?, resetAt: Date?) {
        self.repositories = repositories
        self.nextPage = nextPage
        self.remaining = remaining
        self.resetAt = resetAt
    }
}

public enum SecretRedaction {
    public static func containsCredentialLikeText(_ text: String) -> Bool {
        let lowered = text.lowercased()
        if lowered.contains("ghp_") || lowered.contains("github_pat_") || lowered.contains("gho_") {
            return true
        }
        if lowered.contains("bearer ") { return true }
        return false
    }
}
