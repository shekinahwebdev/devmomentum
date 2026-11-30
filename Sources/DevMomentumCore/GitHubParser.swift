import Foundation

public enum GitHubParser {
    public static func parseProfile(_ data: Data) throws -> GitHubProfile {
        let box = try decode(UserBox.self, from: data)
        guard !box.login.isEmpty else { throw GitHubError.decoding }
        return GitHubProfile(login: box.login, name: box.name, avatarURL: box.avatar_url.flatMap(URL.init(string:)))
    }

    public static func parseSnapshot(_ data: Data) throws -> GitHubSnapshot {
        if let failure = GitHubFailure.graphQLFailure(in: data) {
            throw failure
        }
        let box = try decode(GraphQLBox<SnapshotData>.self, from: data)
        guard let payload = box.data else { throw GitHubError.decoding }
        let year = collection(from: payload.viewer.year)
        let today = collection(from: payload.viewer.today)
        let activities = activities(from: payload.viewer.year)
        let sawPrivate = activities.contains(where: \.isPrivate)
        return GitHubSnapshot(
            profile: GitHubProfile(
                login: payload.viewer.login,
                name: payload.viewer.name,
                avatarURL: payload.viewer.avatarUrl.flatMap(URL.init(string:))
            ),
            year: year,
            today: today,
            activities: activities,
            rateLimit: payload.rateLimit.flatMap(rateLimit(from:)),
            sawPrivateRepository: sawPrivate,
            previousYear: payload.viewer.previousYear.map(collection(from:))
        )
    }

    public static func parseYear(_ data: Data) throws -> ContributionCollection {
        if let failure = GitHubFailure.graphQLFailure(in: data) {
            throw failure
        }
        let box = try decode(GraphQLBox<YearData>.self, from: data)
        guard let payload = box.data else { throw GitHubError.decoding }
        return collection(from: payload.viewer.year)
    }

    public static func parseCommitMessages(_ data: Data) -> [String: String] {
        guard let rows = try? decode([CommitRow].self, from: data) else { return [:] }
        guard let first = rows.first else { return [:] }
        let message = first.commit.message
            .split(whereSeparator: \.isNewline)
            .first
            .map(String.init)?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard let message, !message.isEmpty else { return [:] }
        return ["message": message]
    }

    private static func collection(from box: CollectionBox) -> ContributionCollection {
        var days: [ContributionDay] = []
        var seen: Set<String> = []
        for week in box.contributionCalendar.weeks {
            for day in week.contributionDays {
                guard let key = DateKey(githubDay: day.date), seen.insert(key.raw).inserted else { continue }
                days.append(ContributionDay(
                    date: key,
                    count: day.contributionCount,
                    level: ContributionLevel(rawValue: day.contributionLevel ?? "") ?? (day.contributionCount > 0 ? .firstQuartile : .none),
                    colorHex: day.color ?? ""
                ))
            }
        }
        days.sort { $0.date < $1.date }
        return ContributionCollection(
            totalContributions: box.contributionCalendar.totalContributions,
            commitContributions: box.totalCommitContributions,
            issueContributions: box.totalIssueContributions,
            pullRequestContributions: box.totalPullRequestContributions,
            reviewContributions: box.totalPullRequestReviewContributions,
            repositoryContributions: box.totalRepositoryContributions,
            restrictedCount: box.restrictedContributionsCount,
            hasAnyRestrictedContributions: box.hasAnyRestrictedContributions,
            days: days
        )
    }

    private static func activities(from box: CollectionBox) -> [ActivityEvent] {
        var events: [ActivityEvent] = []
        for group in box.commitContributionsByRepository ?? [] {
            for node in group.contributions.nodes ?? [] {
                guard let node, let when = parseDateTime(node.occurredAt) else { continue }
                events.append(makeEvent(
                    kind: .commits,
                    when: when,
                    repository: group.repository,
                    restricted: node.isRestricted,
                    detail: nil,
                    source: .unavailable,
                    commitCount: node.commitCount
                ))
            }
        }
        for group in box.issueContributionsByRepository ?? [] {
            for node in group.contributions.nodes ?? [] {
                guard let node, let when = parseDateTime(node.occurredAt) else { continue }
                let title = node.issue?.title
                events.append(makeEvent(
                    kind: .issue,
                    when: when,
                    repository: group.repository,
                    restricted: node.isRestricted,
                    detail: node.isRestricted ? nil : title,
                    source: node.isRestricted || title == nil ? .unavailable : .issueTitle,
                    commitCount: 0
                ))
            }
        }
        for group in box.pullRequestContributionsByRepository ?? [] {
            for node in group.contributions.nodes ?? [] {
                guard let node, let when = parseDateTime(node.occurredAt) else { continue }
                let title = node.pullRequest?.title
                events.append(makeEvent(
                    kind: .pullRequest,
                    when: when,
                    repository: group.repository,
                    restricted: node.isRestricted,
                    detail: node.isRestricted ? nil : title,
                    source: node.isRestricted || title == nil ? .unavailable : .pullRequestTitle,
                    commitCount: 0
                ))
            }
        }
        for group in box.pullRequestReviewContributionsByRepository ?? [] {
            for node in group.contributions.nodes ?? [] {
                guard let node, let when = parseDateTime(node.occurredAt) else { continue }
                let title = node.pullRequest?.title
                events.append(makeEvent(
                    kind: .review,
                    when: when,
                    repository: group.repository,
                    restricted: node.isRestricted,
                    detail: node.isRestricted ? nil : title,
                    source: node.isRestricted || title == nil ? .unavailable : .review,
                    commitCount: 0
                ))
            }
        }
        events.sort { $0.occurredAt > $1.occurredAt }
        if events.count > 40 {
            return Array(events.prefix(40))
        }
        return events
    }

    private static func makeEvent(
        kind: ActivityKind,
        when: Date,
        repository: RepoBox,
        restricted: Bool,
        detail: String?,
        source: DetailSource,
        commitCount: Int
    ) -> ActivityEvent {
        let name = restricted ? "" : repository.nameWithOwner
        let id = "\(kind.rawValue)|\(name)|\(when.timeIntervalSince1970)|\(commitCount)|\(detail ?? "")"
        return ActivityEvent(
            id: id,
            occurredAt: when,
            kind: kind,
            repositoryName: name,
            isPrivate: repository.isPrivate || restricted,
            isRestricted: restricted,
            detail: detail,
            detailSource: source,
            commitCount: commitCount
        )
    }

    private static func rateLimit(from box: RateBox) -> RateLimitInfo? {
        guard let reset = parseDateTime(box.resetAt) else { return nil }
        return RateLimitInfo(remaining: box.remaining, limit: box.limit, cost: box.cost, resetAt: reset)
    }

    private static func decode<T: Decodable>(_ type: T.Type, from data: Data) throws -> T {
        do {
            return try JSONDecoder().decode(type, from: data)
        } catch {
            throw GitHubError.decoding
        }
    }

    static func parseDateTime(_ value: String) -> Date? {
        let basic = ISO8601DateFormatter()
        basic.formatOptions = [.withInternetDateTime]
        if let date = basic.date(from: value) { return date }
        let fractional = ISO8601DateFormatter()
        fractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return fractional.date(from: value)
    }

    public static func parseRepositories(_ data: Data) throws -> [GitHubRepository] {
        let rows = try decode([RepoJSON].self, from: data)
        return rows.compactMap { row in
            let fullName = row.full_name.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !fullName.isEmpty else { return nil }
            return GitHubRepository(
                id: row.id,
                fullName: fullName,
                summary: row.description ?? "",
                language: row.language ?? "",
                isPrivate: row.private,
                htmlURL: row.html_url ?? "",
                created: day(row.created_at),
                updated: day(row.updated_at),
                pushed: day(row.pushed_at)
            )
        }
    }

    public static func nextPage(in linkHeader: String?) -> Int? {
        guard let linkHeader else { return nil }
        for part in linkHeader.split(separator: ",") {
            let piece = part.trimmingCharacters(in: .whitespaces)
            guard piece.contains("rel=\"next\""),
                  let start = piece.firstIndex(of: "<"),
                  let end = piece.firstIndex(of: ">") else { continue }
            let url = String(piece[piece.index(after: start)..<end])
            guard let components = URLComponents(string: url),
                  let page = components.queryItems?.first(where: { $0.name == "page" })?.value,
                  let number = Int(page) else { continue }
            return number
        }
        return nil
    }

    private static func day(_ value: String?) -> String {
        guard let value, value.count >= 10 else { return "" }
        let prefix = String(value.prefix(10))
        return DateKey(raw: prefix)?.raw ?? ""
    }
}

private struct RepoJSON: Decodable {
    var id: Int
    var full_name: String
    var description: String?
    var language: String?
    var `private`: Bool
    var html_url: String?
    var created_at: String?
    var updated_at: String?
    var pushed_at: String?
}

public enum GitHubFailure {
    public static func classify(statusCode: Int, headers: [String: String], body: Data) -> GitHubError? {
        if statusCode == 401 { return .unauthorized }
        if statusCode == 429 || isRateLimit(statusCode: statusCode, body: body) {
            return .rateLimited(resetAt: resetDate(from: headers), remaining: remaining(from: headers))
        }
        if statusCode == 403 {
            let text = String(data: body, encoding: .utf8)?.lowercased() ?? ""
            if text.contains("saml") || text.contains("sso") || text.contains("organization") {
                return .organizationRestricted
            }
            if text.contains("scope") || text.contains("permission") || text.contains("resource not accessible") {
                return .insufficientPermissions
            }
        }
        if statusCode >= 400 {
            return .httpStatus(statusCode)
        }
        return graphQLFailure(in: body)
    }

    public static func graphQLFailure(in data: Data) -> GitHubError? {
        guard let box = try? JSONDecoder().decode(GraphQLBox<EmptyData>.self, from: data),
              let errors = box.errors,
              !errors.isEmpty,
              box.data == nil else {
            return nil
        }
        if errors.contains(where: { ($0.type ?? "").uppercased() == "RATE_LIMITED" || $0.message.lowercased().contains("rate limit") }) {
            return .rateLimited(resetAt: nil, remaining: nil)
        }
        if errors.contains(where: { ($0.type ?? "").uppercased() == "UNAUTHORIZED" || $0.message.lowercased().contains("bad credentials") }) {
            return .unauthorized
        }
        let forbidden = errors.filter { ($0.type ?? "").uppercased() == "FORBIDDEN" }
        if forbidden.contains(where: { message in
            let text = message.message.lowercased()
            return text.contains("saml") || text.contains("sso") || text.contains("organization")
        }) {
            return .organizationRestricted
        }
        if !forbidden.isEmpty {
            return .insufficientPermissions
        }
        return .graphQL
    }

    private static func isRateLimit(statusCode: Int, body: Data) -> Bool {
        guard statusCode == 403 || statusCode == 429 else { return false }
        let text = String(data: body, encoding: .utf8)?.lowercased() ?? ""
        return text.contains("rate limit")
    }

    private static func resetDate(from headers: [String: String]) -> Date? {
        let raw = headers.first { $0.key.lowercased() == "x-ratelimit-reset" }?.value
        guard let raw, let seconds = TimeInterval(raw) else { return nil }
        return Date(timeIntervalSince1970: seconds)
    }

    private static func remaining(from headers: [String: String]) -> Int? {
        let raw = headers.first { $0.key.lowercased() == "x-ratelimit-remaining" }?.value
        return raw.flatMap(Int.init)
    }
}

private struct EmptyData: Decodable {}

private struct GraphQLBox<T: Decodable>: Decodable {
    var data: T?
    var errors: [GraphError]?
}

private struct GraphError: Decodable {
    var type: String?
    var message: String
}

private struct UserBox: Decodable {
    var login: String
    var name: String?
    var avatar_url: String?
}

private struct SnapshotData: Decodable {
    var viewer: ViewerBox
    var rateLimit: RateBox?
}

private struct ViewerBox: Decodable {
    var login: String
    var name: String?
    var avatarUrl: String?
    var year: CollectionBox
    var today: CollectionBox
    var previousYear: CollectionBox?
}

private struct YearData: Decodable {
    var viewer: YearViewer
}

private struct YearViewer: Decodable {
    var year: CollectionBox
}

private struct RateBox: Decodable {
    var cost: Int
    var limit: Int
    var remaining: Int
    var resetAt: String
}

private struct CollectionBox: Decodable {
    var hasAnyRestrictedContributions: Bool
    var restrictedContributionsCount: Int
    var totalCommitContributions: Int
    var totalIssueContributions: Int
    var totalPullRequestContributions: Int
    var totalPullRequestReviewContributions: Int
    var totalRepositoryContributions: Int
    var contributionCalendar: CalendarBox
    var commitContributionsByRepository: [CommitRepoBox]?
    var issueContributionsByRepository: [IssueRepoBox]?
    var pullRequestContributionsByRepository: [PullRepoBox]?
    var pullRequestReviewContributionsByRepository: [ReviewRepoBox]?
}

private struct CalendarBox: Decodable {
    var totalContributions: Int
    var weeks: [WeekBox]
}

private struct WeekBox: Decodable {
    var contributionDays: [DayBox]
}

private struct DayBox: Decodable {
    var date: String
    var contributionCount: Int
    var color: String?
    var contributionLevel: String?
    var weekday: Int?
}

private struct RepoBox: Decodable {
    var nameWithOwner: String
    var isPrivate: Bool
}

private struct CommitRepoBox: Decodable {
    var repository: RepoBox
    var contributions: NodeBox<CommitNode>
}

private struct IssueRepoBox: Decodable {
    var repository: RepoBox
    var contributions: NodeBox<IssueNode>
}

private struct PullRepoBox: Decodable {
    var repository: RepoBox
    var contributions: NodeBox<PullNode>
}

private struct ReviewRepoBox: Decodable {
    var repository: RepoBox
    var contributions: NodeBox<ReviewNode>
}

private struct NodeBox<Node: Decodable>: Decodable {
    var nodes: [Node?]?
}

private struct CommitNode: Decodable {
    var occurredAt: String
    var commitCount: Int
    var isRestricted: Bool
}

private struct IssueNode: Decodable {
    var occurredAt: String
    var isRestricted: Bool
    var issue: TitledBox?
}

private struct PullNode: Decodable {
    var occurredAt: String
    var isRestricted: Bool
    var pullRequest: TitledBox?
}

private struct ReviewNode: Decodable {
    var occurredAt: String
    var isRestricted: Bool
    var pullRequest: TitledBox?
}

private struct TitledBox: Decodable {
    var title: String
    var number: Int?
}

private struct CommitRow: Decodable {
    var commit: CommitMessageBox
}

private struct CommitMessageBox: Decodable {
    var message: String
}
