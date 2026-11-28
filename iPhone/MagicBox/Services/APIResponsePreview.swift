import Foundation

enum APIResponsePreview {
    static func redactedJSON(from data: Data) -> String {
        guard !data.isEmpty else {
            return "<empty>"
        }

        guard let object = try? JSONSerialization.jsonObject(with: data) else {
            return "<non-json \(data.count) bytes>"
        }

        let redacted = redactValue(object)
        guard JSONSerialization.isValidJSONObject(redacted),
              let encoded = try? JSONSerialization.data(withJSONObject: redacted),
              let string = String(data: encoded, encoding: .utf8) else {
            return "<unprintable json>"
        }
        return string
    }

    private static func redactValue(_ value: Any) -> Any {
        if let dictionary = value as? [String: Any] {
            return dictionary.mapValues { entry in
                if entry is [String: Any] || entry is [Any] {
                    return redactValue(entry)
                }
                if entry is String {
                    return "<redacted>"
                }
                return entry
            }
        }

        if let array = value as? [Any] {
            return array.map { redactValue($0) }
        }

        return value
    }
}
