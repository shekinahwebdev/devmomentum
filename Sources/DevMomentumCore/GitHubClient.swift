import Foundation

public struct GitHubClient: Sendable {
    public var session: URLSession
    public var sleeper: @Sendable (Duration) async throws -> Void
    public var retryPolicy: RetryPolicy
    public var now: @Sendable () -> Date

    public init(
        session: URLSession = GitHubClient.makeSession(),
        sleeper: @escaping @Sendable (Duration) async throws -> Void = { try await Task.sleep(for: $0) },
        retryPolicy: RetryPolicy = RetryPolicy(),
        now: @escaping @Sendable () -> Date = { Date() }
    ) {
        self.session = session
        self.sleeper = sleeper
        self.retryPolicy = retryPolicy
        self.now = now
    }

    public static func makeSession() -> URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.urlCache = nil
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        configuration.timeoutIntervalForRequest = 30
        configuration.timeoutIntervalForResource = 60
        configuration.httpMaximumConnectionsPerHost = 2
        configuration.waitsForConnectivity = false
        return URLSession(configuration: configuration)
    }

    public func listRepositories(token: String, page: Int) async throws -> RepositoryCatalogPage {
        let trimmed = token.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw GitHubError.unauthorized }
        var components = URLComponents(string: "https://api.github.com/user/repos")
        components?.queryItems = [
            URLQueryItem(name: "per_page", value: "30"),
            URLQueryItem(name: "page", value: String(max(1, page))),
            URLQueryItem(name: "sort", value: "updated"),
            URLQueryItem(name: "direction", value: "desc"),
            URLQueryItem(name: "affiliation", value: "owner,collaborator,organization_member")
        ]
        guard let url = components?.url else { throw GitHubError.network }
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        authorize(&request, token: trimmed)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("2022-11-28", forHTTPHeaderField: "X-GitHub-Api-Version")
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw GitHubError.httpStatus(-1) }
        let headers = http.allHeaderFields.reduce(into: [String: String]()) { result, item in
            if let key = item.key as? String, let value = item.value as? String {
                result[key.lowercased()] = value
            }
        }
        if let failure = GitHubFailure.classify(statusCode: http.statusCode, headers: headers, body: data) {
            throw failure
        }
        let repositories = try GitHubParser.parseRepositories(data)
        let remaining = headers["x-ratelimit-remaining"].flatMap(Int.init)
        let reset = headers["x-ratelimit-reset"].flatMap(TimeInterval.init).map(Date.init(timeIntervalSince1970:))
        return RepositoryCatalogPage(
            repositories: repositories,
            nextPage: GitHubParser.nextPage(in: headers["link"]),
            remaining: remaining,
            resetAt: reset
        )
    }

    public func authenticatedUser(token: String) async throws -> GitHubProfile {
        let trimmed = token.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw GitHubError.unauthorized }
        var request = URLRequest(url: GitHubEndpoints.currentUser)
        request.httpMethod = "GET"
        authorize(&request, token: trimmed)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("2022-11-28", forHTTPHeaderField: "X-GitHub-Api-Version")
        let data = try await send(request)
        return try GitHubParser.parseProfile(data)
    }

    public func fetchSnapshot(token: String, now: Date, calendar: Calendar) async throws -> GitHubSnapshot {
        let trimmed = token.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw GitHubError.unauthorized }
        let variables = try rangeVariables(now: now, calendar: calendar)
        do {
            var snapshot = try await graph(query: GitHubQuery.snapshot, variables: variables, token: trimmed)
            snapshot = await enrich(snapshot, token: trimmed)
            return snapshot
        } catch GitHubError.graphQL {
            return try await graph(query: GitHubQuery.calendarOnly, variables: variables, token: trimmed)
        }
    }

    /// GitHub-counted commits whose contribution dates fall inside the inclusive window.
    /// The calendar total is not used. A failed call throws and does not return zero.
    public func fetchCommitContributions(token: String, from: DateKey, through: DateKey, calendar: Calendar) async throws -> Int {
        let trimmed = token.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw GitHubError.unauthorized }
        guard from <= through else { throw GitHubError.decoding }
        let variables = try boundedVariables(from: from, through: through, calendar: calendar)
        var request = URLRequest(url: GitHubEndpoints.graphQL)
        request.httpMethod = "POST"
        authorize(&request, token: trimmed)
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let body: [String: Any] = ["query": GitHubQuery.yearOnly, "variables": variables]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        let data = try await send(request)
        return try GitHubParser.parseYear(data).commitContributions
    }

    public func fetchYear(token: String, year: Int, calendar: Calendar) async throws -> ContributionCollection {
        let trimmed = token.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw GitHubError.unauthorized }
        let variables = try yearVariables(year: year, calendar: calendar)
        var request = URLRequest(url: GitHubEndpoints.graphQL)
        request.httpMethod = "POST"
        authorize(&request, token: trimmed)
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let body: [String: Any] = ["query": GitHubQuery.yearOnly, "variables": variables]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        let data = try await send(request)
        return try GitHubParser.parseYear(data)
    }

    public func requestDeviceCode(clientID: String, scope: String, now: Date) async throws -> DeviceAuthorization {
        let data = try await deviceRequest(
            url: URL(string: "https://github.com/login/device/code")!,
            fields: ["client_id": clientID, "scope": scope]
        )
        return try DeviceFlow.parseAuthorization(data, now: now)
    }

    public func pollDevice(clientID: String, deviceCode: String, currentInterval: Int) async throws -> DevicePoll {
        let data = try await deviceRequest(
            url: URL(string: "https://github.com/login/oauth/access_token")!,
            fields: [
                "client_id": clientID,
                "device_code": deviceCode,
                "grant_type": "urn:ietf:params:oauth:grant-type:device_code"
            ]
        )
        return DeviceFlow.parsePoll(data, currentInterval: currentInterval)
    }

    private func deviceRequest(url: URL, fields: [String: String]) async throws -> Data {
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.setValue(GitHubEndpoints.userAgent, forHTTPHeaderField: "User-Agent")
        request.httpBody = fields
            .map { key, value in
                "\(key)=\(value.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? "")"
            }
            .sorted()
            .joined(separator: "&")
            .data(using: .utf8)
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw GitHubError.network }
        if http.statusCode == 401 { throw GitHubError.unauthorized }
        if http.statusCode >= 500 { throw GitHubError.httpStatus(http.statusCode) }
        return data
    }

    private func graph(query: String, variables: [String: String], token: String) async throws -> GitHubSnapshot {
        var request = URLRequest(url: GitHubEndpoints.graphQL)
        request.httpMethod = "POST"
        authorize(&request, token: token)
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let body: [String: Any] = ["query": query, "variables": variables]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        let data = try await send(request)
        return try GitHubParser.parseSnapshot(data)
    }

    private func enrich(_ snapshot: GitHubSnapshot, token: String) async -> GitHubSnapshot {
        let repositories = Array(Set(
            snapshot.activities
                .filter { $0.kind == .commits && !$0.isRestricted && $0.repositoryName.contains("/") }
                .map(\.repositoryName)
        )).sorted().prefix(4)
        guard !repositories.isEmpty else { return snapshot }
        var messages: [String: String] = [:]
        for name in repositories {
            if let pair = await latestMessage(repository: name, author: snapshot.profile.login, token: token) {
                messages[pair.0] = pair.1
            }
        }
        return snapshot.applyingCommitMessages(messages)
    }

    private func latestMessage(repository: String, author: String, token: String) async -> (String, String)? {
        let parts = repository.split(separator: "/", maxSplits: 1).map(String.init)
        guard parts.count == 2,
              let owner = parts[0].addingPercentEncoding(withAllowedCharacters: .urlPathAllowed),
              let name = parts[1].addingPercentEncoding(withAllowedCharacters: .urlPathAllowed),
              let author = author.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let url = URL(string: "https://api.github.com/repos/\(owner)/\(name)/commits?author=\(author)&per_page=1") else {
            return nil
        }
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        authorize(&request, token: token)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        do {
            let data = try await send(request)
            let parsed = GitHubParser.parseCommitMessages(data)
            guard let message = parsed["message"] else { return nil }
            return (repository, message)
        } catch {
            return nil
        }
    }

    private func send(_ request: URLRequest) async throws -> Data {
        var attempt = 1
        while true {
            try Task.checkCancellation()
            do {
                let (data, response) = try await session.data(for: request)
                try Task.checkCancellation()
                guard let http = response as? HTTPURLResponse else { throw GitHubError.httpStatus(-1) }
                let headers = http.allHeaderFields.reduce(into: [String: String]()) { result, item in
                    if let key = item.key as? String, let value = item.value as? String {
                        result[key] = value
                    }
                }
                if let failure = GitHubFailure.classify(statusCode: http.statusCode, headers: headers, body: data) {
                    throw failure
                }
                return data
            } catch let error as GitHubError {
                if retryPolicy.shouldRetry(error, attempt: attempt) {
                    try await sleeper(retryPolicy.delay(afterFailedAttempt: attempt))
                    attempt += 1
                    continue
                }
                throw error
            } catch is CancellationError {
                throw GitHubError.cancelled
            } catch let error as URLError where error.code == .cancelled {
                throw GitHubError.cancelled
            } catch {
                let mapped = GitHubError.network
                if retryPolicy.shouldRetry(mapped, attempt: attempt) {
                    try await sleeper(retryPolicy.delay(afterFailedAttempt: attempt))
                    attempt += 1
                    continue
                }
                throw mapped
            }
        }
    }

    private func authorize(_ request: inout URLRequest, token: String) {
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue(GitHubEndpoints.userAgent, forHTTPHeaderField: "User-Agent")
    }

    private func rangeVariables(now: Date, calendar: Calendar) throws -> [String: String] {
        let todayStart = calendar.startOfDay(for: now)
        guard let tomorrow = calendar.date(byAdding: .day, value: 1, to: todayStart) else {
            throw GitHubError.decoding
        }
        let todayEnd = tomorrow.addingTimeInterval(-1)
        let year = calendar.component(.year, from: now)
        var yearComponents = DateComponents()
        yearComponents.year = year
        yearComponents.month = 1
        yearComponents.day = 1
        yearComponents.hour = 0
        guard let yearStart = calendar.date(from: yearComponents) else { throw GitHubError.decoding }
        let previous = try yearVariables(year: year - 1, calendar: calendar)
        return [
            "yearFrom": iso8601(yearStart, calendar: calendar),
            "yearTo": iso8601(todayEnd, calendar: calendar),
            "todayFrom": iso8601(todayStart, calendar: calendar),
            "todayTo": iso8601(todayEnd, calendar: calendar),
            "previousFrom": previous["yearFrom"] ?? "",
            "previousTo": previous["yearTo"] ?? ""
        ]
    }

    private func boundedVariables(from: DateKey, through: DateKey, calendar: Calendar) throws -> [String: String] {
        guard let startDate = from.date(in: calendar), let endDate = through.date(in: calendar) else {
            throw GitHubError.decoding
        }
        var startParts = calendar.dateComponents([.year, .month, .day], from: startDate)
        startParts.hour = 0
        startParts.minute = 0
        startParts.second = 0
        var endParts = calendar.dateComponents([.year, .month, .day], from: endDate)
        endParts.hour = 23
        endParts.minute = 59
        endParts.second = 59
        guard let start = calendar.date(from: startParts), let end = calendar.date(from: endParts) else {
            throw GitHubError.decoding
        }
        return [
            "yearFrom": iso8601(start, calendar: calendar),
            "yearTo": iso8601(end, calendar: calendar)
        ]
    }

    private func yearVariables(year: Int, calendar: Calendar) throws -> [String: String] {
        var startComponents = DateComponents()
        startComponents.year = year
        startComponents.month = 1
        startComponents.day = 1
        startComponents.hour = 0
        var endComponents = DateComponents()
        endComponents.year = year
        endComponents.month = 12
        endComponents.day = 31
        endComponents.hour = 23
        endComponents.minute = 59
        endComponents.second = 59
        guard let start = calendar.date(from: startComponents),
              let end = calendar.date(from: endComponents) else {
            throw GitHubError.decoding
        }
        return [
            "yearFrom": iso8601(start, calendar: calendar),
            "yearTo": iso8601(end, calendar: calendar)
        ]
    }

    private func iso8601(_ date: Date, calendar: Calendar) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        formatter.timeZone = calendar.timeZone
        return formatter.string(from: date)
    }
}
