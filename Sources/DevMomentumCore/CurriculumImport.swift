import Foundation

public struct CurriculumTopicDraft: Equatable, Sendable, Identifiable {
    public var id: UUID
    public var name: String
    public var subtopics: [String]

    public init(id: UUID = UUID(), name: String, subtopics: [String] = []) {
        self.id = id
        self.name = name
        self.subtopics = subtopics
    }
}

public struct CurriculumModuleDraft: Equatable, Sendable, Identifiable {
    public var id: UUID
    public var name: String
    public var topics: [CurriculumTopicDraft]

    public init(id: UUID = UUID(), name: String, topics: [CurriculumTopicDraft] = []) {
        self.id = id
        self.name = name
        self.topics = topics
    }
}

public struct CurriculumDraft: Equatable, Sendable {
    public var modules: [CurriculumModuleDraft]
    public var warnings: [String]

    public init(modules: [CurriculumModuleDraft], warnings: [String] = []) {
        self.modules = modules
        self.warnings = warnings
    }

    public var topicCount: Int {
        modules.reduce(0) { $0 + $1.topics.count }
    }
}

public enum CurriculumImport {
    public static func parse(_ raw: String) -> CurriculumDraft {
        let text = raw.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return CurriculumDraft(modules: [], warnings: ["Paste a roadmap before importing."])
        }
        if trimmed.first == "{" || trimmed.first == "[" {
            return parseJSON(trimmed)
        }
        if looksLikeMarkdown(trimmed) {
            return parseMarkdown(trimmed)
        }
        return parsePlain(trimmed)
    }

    public static func topics(from draft: CurriculumDraft, baseline: Bool) -> [LearningTopic] {
        draft.modules.flatMap { module in
            module.topics.compactMap { topic -> LearningTopic? in
                let name = topic.name.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !name.isEmpty else { return nil }
                let subtopics = topic.subtopics.compactMap { item -> LearningSubtopic? in
                    let cleaned = item.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !cleaned.isEmpty else { return nil }
                    return LearningSubtopic(name: cleaned)
                }
                return LearningTopic(
                    name: name,
                    subtopics: subtopics,
                    standing: baseline ? .completed : .upcoming,
                    moduleName: module.name == "Topics" ? "" : module.name,
                    isBaseline: baseline
                )
            }
        }
    }

    private static func looksLikeMarkdown(_ text: String) -> Bool {
        text.split(separator: "\n").contains { line in
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            return trimmed.hasPrefix("#") || trimmed.hasPrefix("- ") || trimmed.hasPrefix("* ")
        }
    }

    private static func parseJSON(_ text: String) -> CurriculumDraft {
        guard let data = text.data(using: .utf8),
              let value = try? JSONSerialization.jsonObject(with: data) else {
            return CurriculumDraft(modules: [], warnings: ["This text starts like JSON, but it is not valid JSON. Edit it or switch to a line list."])
        }
        if let array = value as? [Any] {
            let topics = stringsAndObjects(array)
            guard !topics.isEmpty else {
                return CurriculumDraft(modules: [], warnings: ["The JSON array did not contain topic names."])
            }
            return CurriculumDraft(modules: [CurriculumModuleDraft(name: "Topics", topics: topics)])
        }
        guard let object = value as? [String: Any] else {
            return CurriculumDraft(modules: [], warnings: ["The JSON root must be an object or an array of topics."])
        }
        if let modules = object["modules"] as? [Any] {
            let parsed = modules.compactMap(module(from:))
            guard !parsed.isEmpty else {
                return CurriculumDraft(modules: [], warnings: ["No modules with topic names were found. Expected modules[].name and modules[].topics."])
            }
            return CurriculumDraft(modules: parsed)
        }
        if let topics = object["topics"] as? [Any] {
            let parsed = stringsAndObjects(topics)
            guard !parsed.isEmpty else {
                return CurriculumDraft(modules: [], warnings: ["The topics array did not contain names."])
            }
            return CurriculumDraft(modules: [CurriculumModuleDraft(name: "Topics", topics: parsed)])
        }
        return CurriculumDraft(modules: [], warnings: ["JSON needs a modules array or a topics array. Nothing else was imported."])
    }

    private static func module(from value: Any) -> CurriculumModuleDraft? {
        if let name = value as? String {
            let cleaned = name.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !cleaned.isEmpty else { return nil }
            return CurriculumModuleDraft(name: cleaned)
        }
        guard let object = value as? [String: Any] else { return nil }
        let name = (object["name"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let topics = stringsAndObjects(object["topics"] as? [Any] ?? [])
        guard !name.isEmpty || !topics.isEmpty else { return nil }
        return CurriculumModuleDraft(name: name.isEmpty ? "Module" : name, topics: topics)
    }

    private static func stringsAndObjects(_ values: [Any]) -> [CurriculumTopicDraft] {
        values.compactMap { value in
            if let name = value as? String {
                let cleaned = name.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !cleaned.isEmpty else { return nil }
                return CurriculumTopicDraft(name: cleaned)
            }
            guard let object = value as? [String: Any],
                  let name = (object["name"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !name.isEmpty else { return nil }
            let subtopics = (object["subtopics"] as? [String] ?? []).map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
            return CurriculumTopicDraft(name: name, subtopics: subtopics)
        }
    }

    private static func parseMarkdown(_ text: String) -> CurriculumDraft {
        var modules: [CurriculumModuleDraft] = []
        var current = CurriculumModuleDraft(name: "Topics")
        var warnings: [String] = []
        for rawLine in text.split(separator: "\n", omittingEmptySubsequences: false) {
            let line = String(rawLine)
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty { continue }
            if trimmed.hasPrefix("#") {
                if !current.topics.isEmpty || current.name != "Topics" {
                    modules.append(current)
                }
                let name = trimmed.drop { $0 == "#" || $0 == " " }
                current = CurriculumModuleDraft(name: name.isEmpty ? "Module" : String(name))
                continue
            }
            if let item = listItem(line) {
                if item.nested, var topic = current.topics.popLast() {
                    topic.subtopics.append(item.text)
                    current.topics.append(topic)
                } else {
                    current.topics.append(CurriculumTopicDraft(name: item.text))
                }
                continue
            }
            if trimmed.count <= 80 {
                current.topics.append(CurriculumTopicDraft(name: trimmed))
            } else {
                warnings.append("Skipped a long line that was not a heading or a list item.")
            }
        }
        if !current.topics.isEmpty || !modules.isEmpty {
            modules.append(current)
        }
        modules.removeAll { $0.topics.isEmpty && $0.name == "Topics" }
        if modules.allSatisfy(\.topics.isEmpty) {
            warnings.append("No topics were detected. Use headings for modules and bullet lines for topics.")
        }
        return CurriculumDraft(modules: modules.filter { !$0.topics.isEmpty || $0.name != "Topics" }, warnings: warnings)
    }

    private static func listItem(_ line: String) -> (nested: Bool, text: String)? {
        let indent = line.prefix { $0 == " " || $0 == "\t" }.count
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        guard trimmed.hasPrefix("- ") || trimmed.hasPrefix("* ") else { return nil }
        let text = String(trimmed.dropFirst(2)).trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return nil }
        return (indent >= 2, text)
    }

    private static func parsePlain(_ text: String) -> CurriculumDraft {
        var modules: [CurriculumModuleDraft] = []
        var current = CurriculumModuleDraft(name: "Topics")
        for rawLine in text.split(separator: "\n") {
            let line = String(rawLine).trimmingCharacters(in: .whitespaces)
            guard !line.isEmpty else { continue }
            if line.hasSuffix(":"), line.count > 1 {
                if !current.topics.isEmpty { modules.append(current) }
                current = CurriculumModuleDraft(name: String(line.dropLast()).trimmingCharacters(in: .whitespaces))
            } else {
                current.topics.append(CurriculumTopicDraft(name: line))
            }
        }
        if !current.topics.isEmpty { modules.append(current) }
        guard !modules.isEmpty else {
            return CurriculumDraft(modules: [], warnings: ["No topic lines were found."])
        }
        return CurriculumDraft(modules: modules)
    }
}
