import Foundation
import Testing
@testable import DevMomentumCore

struct GitHubParsingTests {
    @Test func snapshotKeepsCalendarTotalsSeparateFromActivitySamples() throws {
        let snapshot = try GitHubParser.parseSnapshot(Data(Fixtures.snapshot.utf8))
        #expect(snapshot.profile.login == "octocat")
        #expect(snapshot.year.totalContributions == 15)
        #expect(snapshot.year.commitContributions == 8)
        #expect(ContributionMath.canonicalTotal(of: snapshot.year) == 15)
        #expect(ContributionMath.categorySum(of: snapshot.year) == 12)
        #expect(ContributionMath.canonicalTotal(of: snapshot.year) != ContributionMath.categorySum(of: snapshot.year))
        let activityCommits = snapshot.activities.filter { $0.kind == .commits }.reduce(0) { $0 + $1.commitCount }
        #expect(activityCommits == 7)
        #expect(activityCommits != snapshot.year.commitContributions)
        #expect(snapshot.today.commitContributions == 0)
        #expect(snapshot.today.totalContributions == 0)
        let restricted = snapshot.activities.first { $0.isRestricted }
        #expect(restricted?.repositoryName.isEmpty == true)
        let explanation = PrivateContributionCopy.explanation(restrictedCount: 0, hasRestricted: false, sawPrivateRepository: snapshot.sawPrivateRepository)
        #expect(explanation.contains("does not mean"))
        #expect(!explanation.contains("private contributions: 0"))
    }

    @Test func privateRepositoryCanBeMaskedWithoutChangingStoredCounts() throws {
        let snapshot = try GitHubParser.parseSnapshot(Data(Fixtures.snapshot.utf8))
        let privateEvent = try #require(snapshot.activities.first { $0.isPrivate && !$0.isRestricted })
        #expect(ActivityPrivacy.repositoryLabel(privateEvent, maskPrivate: true) == "Private repository")
        #expect(ActivityPrivacy.repositoryLabel(privateEvent, maskPrivate: false) == "octocat/secret-notes")
        #expect(ActivityPrivacy.detailLabel(privateEvent, maskPrivate: true) == "Details hidden")
        #expect(snapshot.year.commitContributions == 8)
    }

    @Test func unauthorizedAndRateLimitDoNotLookLikeEmptyDays() {
        let tokenBody = #"{"message":"Bad credentials for ghp_secretToken and repo secret/employer-repo"}"#
        let unauthorized = GitHubFailure.classify(statusCode: 401, headers: [:], body: Data(tokenBody.utf8))
        #expect(unauthorized == .unauthorized)
        #expect(unauthorized?.safeSummary.contains("ghp_") == false)
        #expect(unauthorized?.safeSummary.contains("employer-repo") == false)

        let limited = GitHubFailure.classify(
            statusCode: 403,
            headers: ["X-RateLimit-Remaining": "0", "X-RateLimit-Reset": "1700003600"],
            body: Data(#"{"message":"API rate limit exceeded"}"#.utf8)
        )
        guard case .rateLimited(let reset, let remaining) = limited else {
            Issue.record("Rate limit was not classified")
            return
        }
        #expect(remaining == 0)
        #expect(reset == Date(timeIntervalSince1970: 1_700_003_600))

        let graph = GitHubFailure.graphQLFailure(in: Data(Fixtures.rateLimited.utf8))
        #expect(graph == .rateLimited(resetAt: nil, remaining: nil))
    }

    @Test func queriesAreReadOnly() {
        #expect(GitHubQuery.declaresMutation == false)
    }

    @Test func applyingACommitMessageDoesNotChangeTotals() throws {
        let snapshot = try GitHubParser.parseSnapshot(Data(Fixtures.snapshot.utf8))
        let updated = snapshot.applyingCommitMessages(["octocat/DevMomentum": "Add sync coordinator"])
        #expect(updated.year == snapshot.year)
        #expect(updated.today == snapshot.today)
        let detail = updated.activities.first { $0.repositoryName == "octocat/DevMomentum" }?.detail
        #expect(detail == "Add sync coordinator")
    }
}

struct GitHubClientTests {
    @Test func clientHandlesAuthRateAndNetworkWithoutInventingActivity() async throws {
        let gate = ClientLock()
        try await gate.run {
            let counter = AttemptCounter()
            let header = HeaderBox()
            StubURLProtocol.handler = { request in
                header.value = request.value(forHTTPHeaderField: "Authorization")
                _ = counter.next()
                let response = HTTPURLResponse(url: request.url!, statusCode: 401, httpVersion: nil, headerFields: nil)!
                return (response, Data(#"{"message":"Bad credentials ghp_secretToken"}"#.utf8))
            }
            let client = GitHubClient(session: StubURLProtocol.session(), sleeper: { _ in }, retryPolicy: RetryPolicy(maxAttempts: 3))
            await #expect(throws: GitHubError.unauthorized) {
                _ = try await client.fetchSnapshot(token: "test-token", now: Date(), calendar: Calendar(identifier: .gregorian))
            }
            #expect(counter.value == 1)
            #expect(header.value == "Bearer test-token")
            #expect(GitHubError.unauthorized.safeSummary.contains("ghp_") == false)

            let retries = AttemptCounter()
            let delays = DelayList()
            StubURLProtocol.handler = { request in
                let attempt = retries.next()
                if attempt < 3 {
                    let response = HTTPURLResponse(url: request.url!, statusCode: 503, httpVersion: nil, headerFields: nil)!
                    return (response, Data())
                }
                let response = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
                return (response, Data(Fixtures.minimalSnapshot.utf8))
            }
            let retrying = GitHubClient(
                session: StubURLProtocol.session(),
                sleeper: { duration in delays.add(duration) },
                retryPolicy: RetryPolicy(maxAttempts: 3)
            )
            let snapshot = try await retrying.fetchSnapshot(token: "test-token", now: Date(), calendar: Calendar(identifier: .gregorian))
            #expect(snapshot.profile.login == "octocat")
            #expect(retries.value == 3)
            #expect(delays.count == 2)

            StubURLProtocol.handler = { _ in
                throw URLError(.notConnectedToInternet)
            }
            let offline = GitHubClient(session: StubURLProtocol.session(), sleeper: { _ in }, retryPolicy: RetryPolicy(maxAttempts: 1))
            await #expect(throws: GitHubError.network) {
                _ = try await offline.authenticatedUser(token: "test-token")
            }
            StubURLProtocol.handler = nil
        }
    }
}

actor ClientLock {
    func run(_ body: @Sendable () async throws -> Void) async throws {
        try await body()
    }
}

final class HeaderBox: @unchecked Sendable {
    private let lock = NSLock()
    private var stored: String?
    var value: String? {
        get {
            lock.lock()
            defer { lock.unlock() }
            return stored
        }
        set {
            lock.lock()
            stored = newValue
            lock.unlock()
        }
    }
}

final class AttemptCounter: @unchecked Sendable {
    private let lock = NSLock()
    private(set) var value = 0
    func next() -> Int {
        lock.lock()
        defer { lock.unlock() }
        value += 1
        return value
    }
}

final class DelayList: @unchecked Sendable {
    private let lock = NSLock()
    private var values: [Duration] = []
    var count: Int {
        lock.lock()
        defer { lock.unlock() }
        return values.count
    }
    func add(_ duration: Duration) {
        lock.lock()
        values.append(duration)
        lock.unlock()
    }
}

actor TestGate {
    static let shared = TestGate()
    func run(_ body: @Sendable () async throws -> Void) async rethrows {
        try await body()
    }
}

final class StubURLProtocol: URLProtocol, @unchecked Sendable {
    nonisolated(unsafe) static var handler: (@Sendable (URLRequest) throws -> (HTTPURLResponse, Data))?

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let handler = Self.handler else {
            client?.urlProtocol(self, didFailWithError: URLError(.badServerResponse))
            return
        }
        do {
            let (response, data) = try handler(request)
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}

    static func session() -> URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [StubURLProtocol.self]
        return URLSession(configuration: configuration)
    }
}

enum Fixtures {
    static let minimalSnapshot = """
    {"data":{"viewer":{"login":"octocat","name":"The Octocat","avatarUrl":"https://example.com/a.png","year":{"hasAnyRestrictedContributions":false,"restrictedContributionsCount":0,"totalCommitContributions":1,"totalIssueContributions":0,"totalPullRequestContributions":0,"totalPullRequestReviewContributions":0,"totalRepositoryContributions":0,"contributionCalendar":{"totalContributions":1,"weeks":[{"contributionDays":[{"date":"2026-11-30","contributionCount":1,"color":"#216e39","contributionLevel":"FOURTH_QUARTILE","weekday":1}]}]}},"today":{"hasAnyRestrictedContributions":false,"restrictedContributionsCount":0,"totalCommitContributions":1,"totalIssueContributions":0,"totalPullRequestContributions":0,"totalPullRequestReviewContributions":0,"totalRepositoryContributions":0,"contributionCalendar":{"totalContributions":1,"weeks":[{"contributionDays":[{"date":"2026-11-30","contributionCount":1,"color":"#216e39","contributionLevel":"FOURTH_QUARTILE","weekday":1}]}]}}},"rateLimit":{"cost":1,"limit":5000,"remaining":4999,"resetAt":"2026-11-30T20:00:00Z"}}}
    """

    static let rateLimited = """
    {"data":null,"errors":[{"type":"RATE_LIMITED","message":"API rate limit exceeded for a token"}]}
    """

    static let snapshot = """
    {
      "data": {
        "viewer": {
          "login": "octocat",
          "name": "The Octocat",
          "avatarUrl": "https://example.com/a.png",
          "year": {
            "hasAnyRestrictedContributions": false,
            "restrictedContributionsCount": 0,
            "totalCommitContributions": 8,
            "totalIssueContributions": 1,
            "totalPullRequestContributions": 2,
            "totalPullRequestReviewContributions": 1,
            "totalRepositoryContributions": 0,
            "contributionCalendar": {
              "totalContributions": 15,
              "weeks": [
                {
                  "contributionDays": [
                    {"date": "2026-11-29", "contributionCount": 2, "color": "#40c463", "contributionLevel": "SECOND_QUARTILE", "weekday": 0},
                    {"date": "2026-11-30", "contributionCount": 0, "color": "#ebedf0", "contributionLevel": "NONE", "weekday": 1}
                  ]
                }
              ]
            },
            "commitContributionsByRepository": [
              {
                "repository": {"nameWithOwner": "octocat/DevMomentum", "isPrivate": false},
                "contributions": {"nodes": [{"occurredAt": "2026-11-30T15:04:05Z", "commitCount": 5, "isRestricted": false}]}
              },
              {
                "repository": {"nameWithOwner": "octocat/secret-notes", "isPrivate": true},
                "contributions": {"nodes": [{"occurredAt": "2026-11-29T12:00:00Z", "commitCount": 1, "isRestricted": false}]}
              },
              {
                "repository": {"nameWithOwner": "secret/hidden", "isPrivate": true},
                "contributions": {"nodes": [{"occurredAt": "2026-11-28T12:00:00Z", "commitCount": 1, "isRestricted": true}]}
              }
            ],
            "issueContributionsByRepository": [
              {
                "repository": {"nameWithOwner": "octocat/DevMomentum", "isPrivate": false},
                "contributions": {"nodes": [{"occurredAt": "2026-11-27T12:00:00Z", "isRestricted": false, "issue": {"title": "Document sync", "number": 4}}]}
              }
            ]
          },
          "today": {
            "hasAnyRestrictedContributions": false,
            "restrictedContributionsCount": 0,
            "totalCommitContributions": 0,
            "totalIssueContributions": 0,
            "totalPullRequestContributions": 0,
            "totalPullRequestReviewContributions": 0,
            "totalRepositoryContributions": 0,
            "contributionCalendar": {
              "totalContributions": 0,
              "weeks": [
                {"contributionDays": [{"date": "2026-11-30", "contributionCount": 0, "color": "#ebedf0", "contributionLevel": "NONE", "weekday": 1}]}
              ]
            }
          }
        },
        "rateLimit": {"cost": 1, "limit": 5000, "remaining": 4900, "resetAt": "2026-11-30T20:00:00Z"}
      }
    }
    """
}
