import Foundation

public enum GitHubQuery {
    public static let snapshot = """
    query Snapshot($yearFrom: DateTime!, $yearTo: DateTime!, $todayFrom: DateTime!, $todayTo: DateTime!, $previousFrom: DateTime!, $previousTo: DateTime!) {
      viewer {
        login
        name
        avatarUrl
        year: contributionsCollection(from: $yearFrom, to: $yearTo) {
          hasAnyRestrictedContributions
          restrictedContributionsCount
          totalCommitContributions
          totalIssueContributions
          totalPullRequestContributions
          totalPullRequestReviewContributions
          totalRepositoryContributions
          contributionCalendar {
            totalContributions
            weeks {
              contributionDays {
                date
                contributionCount
                color
                contributionLevel
                weekday
              }
            }
          }
          commitContributionsByRepository(maxRepositories: 8) {
            repository { nameWithOwner isPrivate }
            contributions(first: 4) {
              nodes { occurredAt commitCount isRestricted }
            }
          }
          issueContributionsByRepository(maxRepositories: 5) {
            repository { nameWithOwner isPrivate }
            contributions(first: 2) {
              nodes { occurredAt isRestricted issue { title number } }
            }
          }
          pullRequestContributionsByRepository(maxRepositories: 5) {
            repository { nameWithOwner isPrivate }
            contributions(first: 2) {
              nodes { occurredAt isRestricted pullRequest { title number } }
            }
          }
          pullRequestReviewContributionsByRepository(maxRepositories: 5) {
            repository { nameWithOwner isPrivate }
            contributions(first: 2) {
              nodes { occurredAt isRestricted pullRequest { title number } }
            }
          }
        }
        previousYear: contributionsCollection(from: $previousFrom, to: $previousTo) {
          hasAnyRestrictedContributions
          restrictedContributionsCount
          totalCommitContributions
          totalIssueContributions
          totalPullRequestContributions
          totalPullRequestReviewContributions
          totalRepositoryContributions
          contributionCalendar {
            totalContributions
            weeks {
              contributionDays { date contributionCount color contributionLevel weekday }
            }
          }
        }
        today: contributionsCollection(from: $todayFrom, to: $todayTo) {
          hasAnyRestrictedContributions
          restrictedContributionsCount
          totalCommitContributions
          totalIssueContributions
          totalPullRequestContributions
          totalPullRequestReviewContributions
          totalRepositoryContributions
          contributionCalendar {
            totalContributions
            weeks {
              contributionDays { date contributionCount contributionLevel color weekday }
            }
          }
        }
      }
      rateLimit { cost limit remaining resetAt }
    }
    """

    public static let calendarOnly = """
    query Calendar($yearFrom: DateTime!, $yearTo: DateTime!, $todayFrom: DateTime!, $todayTo: DateTime!, $previousFrom: DateTime!, $previousTo: DateTime!) {
      viewer {
        login
        name
        avatarUrl
        year: contributionsCollection(from: $yearFrom, to: $yearTo) {
          hasAnyRestrictedContributions
          restrictedContributionsCount
          totalCommitContributions
          totalIssueContributions
          totalPullRequestContributions
          totalPullRequestReviewContributions
          totalRepositoryContributions
          contributionCalendar {
            totalContributions
            weeks {
              contributionDays { date contributionCount color contributionLevel weekday }
            }
          }
        }
        previousYear: contributionsCollection(from: $previousFrom, to: $previousTo) {
          hasAnyRestrictedContributions
          restrictedContributionsCount
          totalCommitContributions
          totalIssueContributions
          totalPullRequestContributions
          totalPullRequestReviewContributions
          totalRepositoryContributions
          contributionCalendar {
            totalContributions
            weeks {
              contributionDays { date contributionCount color contributionLevel weekday }
            }
          }
        }
        today: contributionsCollection(from: $todayFrom, to: $todayTo) {
          hasAnyRestrictedContributions
          restrictedContributionsCount
          totalCommitContributions
          totalIssueContributions
          totalPullRequestContributions
          totalPullRequestReviewContributions
          totalRepositoryContributions
          contributionCalendar {
            totalContributions
            weeks {
              contributionDays { date contributionCount contributionLevel color weekday }
            }
          }
        }
      }
      rateLimit { cost limit remaining resetAt }
    }
    """

    public static let yearOnly = """
    query Year($yearFrom: DateTime!, $yearTo: DateTime!) {
      viewer {
        year: contributionsCollection(from: $yearFrom, to: $yearTo) {
          hasAnyRestrictedContributions
          restrictedContributionsCount
          totalCommitContributions
          totalIssueContributions
          totalPullRequestContributions
          totalPullRequestReviewContributions
          totalRepositoryContributions
          contributionCalendar {
            totalContributions
            weeks {
              contributionDays { date contributionCount color contributionLevel weekday }
            }
          }
        }
      }
      rateLimit { cost limit remaining resetAt }
    }
    """

    public static var declaresMutation: Bool {
        [snapshot, calendarOnly, yearOnly].contains { $0.contains("mutation") }
    }
}

public enum GitHubEndpoints {
    public static let graphQL = URL(string: "https://api.github.com/graphql")!
    public static let currentUser = URL(string: "https://api.github.com/user")!
    public static let userAgent = "DevMomentum/0.1"
}
