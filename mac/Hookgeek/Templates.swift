import Foundation

/// Minimal `{{path.to.value}}` renderer.
/// `payload` is the same context the service builds:
/// `{ method, headers, query, body, raw_body, listener_name }`
enum Template {
    static func render(_ template: String, context: [String: Any]) -> String {
        var out = ""
        var i = template.startIndex
        while i < template.endIndex {
            if template[i...].hasPrefix("{{"),
               let close = template.range(of: "}}", range: i..<template.endIndex) {
                let start = template.index(i, offsetBy: 2)
                let path = template[start..<close.lowerBound].trimmingCharacters(in: .whitespaces)
                out += stringify(resolve(path: path, in: context))
                i = close.upperBound
            } else {
                out.append(template[i])
                i = template.index(after: i)
            }
        }
        return out
    }

    static func resolve(path: String, in context: Any?) -> Any? {
        guard !path.isEmpty else { return context }
        var current: Any? = context
        for segment in path.split(separator: ".") {
            current = step(into: current, key: String(segment))
            if current == nil { return nil }
        }
        return current
    }

    private static func step(into value: Any?, key: String) -> Any? {
        guard let value else { return nil }
        if let dict = value as? [String: Any] { return dict[key] }
        if let idx = Int(key), let arr = value as? [Any], idx >= 0, idx < arr.count {
            return arr[idx]
        }
        return nil
    }

    static func stringify(_ v: Any?) -> String {
        guard let v else { return "" }
        if v is NSNull { return "" }
        if let s = v as? String { return s }
        if let b = v as? Bool { return b ? "true" : "false" }
        if let n = v as? Int { return String(n) }
        if let d = v as? Double {
            return d.truncatingRemainder(dividingBy: 1) == 0 ? String(Int(d)) : String(d)
        }
        if let data = try? JSONSerialization.data(withJSONObject: v, options: [.fragmentsAllowed]),
           let s = String(data: data, encoding: .utf8) {
            return s
        }
        return String(describing: v)
    }
}

/// Tiny JSONPath: supports `$.a.b.c` only. Empty/absent expression = always match.
/// A payload "matches" if the resolved value is non-nil and non-false.
enum JSONPathFilter {
    static func matches(_ expr: String?, context: [String: Any]) -> Bool {
        guard let expr, !expr.trimmingCharacters(in: .whitespaces).isEmpty else { return true }
        var path = expr.trimmingCharacters(in: .whitespaces)
        if path.hasPrefix("$.") { path.removeFirst(2) }
        else if path.hasPrefix("$") { path.removeFirst() }
        let v = Template.resolve(path: path, in: context)
        if v == nil || v is NSNull { return false }
        if let b = v as? Bool { return b }
        if let s = v as? String { return !s.isEmpty }
        if let arr = v as? [Any] { return !arr.isEmpty }
        return true
    }
}

/// Flatten a JSON payload into ordered (path, displayValue) rows for the tree view.
enum PayloadFlattener {
    struct Row: Identifiable, Hashable {
        let id: String   // unique path
        let depth: Int
        let key: String
        let path: String        // mustache-style: body.repository.full_name
        let displayValue: String
        let isContainer: Bool
    }

    static func flatten(_ value: Any?, prefix: String = "", depth: Int = 0, into rows: inout [Row]) {
        guard let value else { return }
        if let dict = value as? [String: Any] {
            for k in dict.keys.sorted() {
                let path = prefix.isEmpty ? k : "\(prefix).\(k)"
                let child = dict[k]
                let isContainer = (child is [String: Any]) || (child is [Any])
                rows.append(Row(
                    id: path,
                    depth: depth,
                    key: k,
                    path: path,
                    displayValue: isContainer ? containerPreview(child) : Template.stringify(child),
                    isContainer: isContainer
                ))
                if isContainer { flatten(child, prefix: path, depth: depth + 1, into: &rows) }
            }
        } else if let arr = value as? [Any] {
            for (i, child) in arr.enumerated() {
                let path = "\(prefix).\(i)"
                let isContainer = (child is [String: Any]) || (child is [Any])
                rows.append(Row(
                    id: path,
                    depth: depth,
                    key: "[\(i)]",
                    path: path,
                    displayValue: isContainer ? containerPreview(child) : Template.stringify(child),
                    isContainer: isContainer
                ))
                if isContainer { flatten(child, prefix: path, depth: depth + 1, into: &rows) }
            }
        }
    }

    private static func containerPreview(_ value: Any?) -> String {
        if let d = value as? [String: Any] { return "{ \(d.count) keys }" }
        if let a = value as? [Any] { return "[ \(a.count) items ]" }
        return ""
    }
}
