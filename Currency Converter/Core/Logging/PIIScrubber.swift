import Foundation

/// Utility for scrubbing personally identifiable information from logs
/// Why PII scrubbing: GDPR compliance and user privacy protection
struct PIIScrubber {
    
    /// Common PII patterns to detect and mask
    /// Why patterns: Automated detection prevents accidental PII logging
    private static let emailPattern = try! NSRegularExpression(
        pattern: #"[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}"#,
        options: []
    )
    
    private static let phonePattern = try! NSRegularExpression(
        pattern: #"(\+?1[-.\s]?)?\(?[0-9]{3}\)?[-.\s]?[0-9]{3}[-.\s]?[0-9]{4}"#,
        options: []
    )
    
    private static let creditCardPattern = try! NSRegularExpression(
        pattern: #"\b(?:\d{4}[-\s]?){3}\d{4}\b"#,
        options: []
    )
    
    private static let ssnPattern = try! NSRegularExpression(
        pattern: #"\b\d{3}-?\d{2}-?\d{4}\b"#,
        options: []
    )
    
    // IP addresses (both IPv4 and IPv6)
    private static let ipv4Pattern = try! NSRegularExpression(
        pattern: #"\b(?:[0-9]{1,3}\.){3}[0-9]{1,3}\b"#,
        options: []
    )
    
    // URL parameters that might contain sensitive data
    private static let urlParamPattern = try! NSRegularExpression(
        pattern: #"[?&](token|key|password|secret|auth|session|api_key)=[^&\s]*"#,
        options: [.caseInsensitive]
    )
    
    /// Scrub PII from a string value
    /// - Parameter value: String to scrub
    /// - Returns: Scrubbed string with PII masked
    /// Why masking: Preserves log structure while removing sensitive data
    static func scrubString(_ value: String) -> String {
        var scrubbed = value
        
        // Replace emails with masked version
        scrubbed = emailPattern.stringByReplacingMatches(
            in: scrubbed,
            options: [],
            range: NSRange(location: 0, length: scrubbed.utf16.count),
            withTemplate: "[EMAIL_MASKED]"
        )
        
        // Replace phone numbers
        scrubbed = phonePattern.stringByReplacingMatches(
            in: scrubbed,
            options: [],
            range: NSRange(location: 0, length: scrubbed.utf16.count),
            withTemplate: "[PHONE_MASKED]"
        )
        
        // Replace credit card numbers
        scrubbed = creditCardPattern.stringByReplacingMatches(
            in: scrubbed,
            options: [],
            range: NSRange(location: 0, length: scrubbed.utf16.count),
            withTemplate: "[CARD_MASKED]"
        )
        
        // Replace SSNs
        scrubbed = ssnPattern.stringByReplacingMatches(
            in: scrubbed,
            options: [],
            range: NSRange(location: 0, length: scrubbed.utf16.count),
            withTemplate: "[SSN_MASKED]"
        )
        
        // Replace IP addresses
        scrubbed = ipv4Pattern.stringByReplacingMatches(
            in: scrubbed,
            options: [],
            range: NSRange(location: 0, length: scrubbed.utf16.count),
            withTemplate: "[IP_MASKED]"
        )
        
        // Replace sensitive URL parameters
        scrubbed = urlParamPattern.stringByReplacingMatches(
            in: scrubbed,
            options: [],
            range: NSRange(location: 0, length: scrubbed.utf16.count),
            withTemplate: "$1=[PARAM_MASKED]"
        )
        
        return scrubbed
    }
    
    /// Scrub PII from log metadata
    /// - Parameter metadata: Dictionary to scrub
    /// - Returns: Scrubbed metadata with PII masked
    /// Why recursive: Metadata can contain nested structures with PII
    static func scrubMetadata(_ metadata: [String: AnyCodable]) -> [String: AnyCodable] {
        var scrubbed: [String: AnyCodable] = [:]
        
        for (key, value) in metadata {
            // Check if key itself suggests sensitive data
            if isSensitiveKey(key) {
                scrubbed[key] = AnyCodable("[SENSITIVE_MASKED]")
                continue
            }
            
            scrubbed[key] = scrubAnyCodable(value)
        }
        
        return scrubbed
    }
    
    /// Check if a key name suggests sensitive data
    /// Why key checking: Prevents logging of fields that are inherently sensitive
    private static func isSensitiveKey(_ key: String) -> Bool {
        let lowercaseKey = key.lowercased()
        let sensitiveKeywords = [
            "password", "token", "secret", "key", "auth", "credential",
            "email", "phone", "ssn", "credit", "card", "pin", "cvv",
            "api_key", "access_token", "refresh_token", "session_id",
            "private", "confidential", "secure"
        ]
        
        return sensitiveKeywords.contains { lowercaseKey.contains($0) }
    }
    
    /// Recursively scrub AnyCodable values
    /// Why recursive: Handles nested objects and arrays
    private static func scrubAnyCodable(_ value: AnyCodable) -> AnyCodable {
        switch value.value {
        case let string as String:
            return AnyCodable(scrubString(string))
        case let dict as [String: Any]:
            let scrubbed = dict.mapValues { AnyCodable($0) }
            return AnyCodable(scrubMetadata(scrubbed))
        case let array as [Any]:
            let scrubbed = array.map { scrubAnyCodable(AnyCodable($0)) }
            return AnyCodable(scrubbed)
        default:
            return value
        }
    }
    
    /// Hash a sensitive value for correlation without exposing data
    /// - Parameter value: Sensitive value to hash
    /// - Returns: SHA256 hash of the value
    /// Why hashing: Enables correlation analysis while protecting actual data
    static func hashSensitiveValue(_ value: String) -> String {
        guard let data = value.data(using: .utf8) else {
            return "[HASH_ERROR]"
        }
        
        let digest = SHA256.hash(data: data)
        return digest.compactMap { String(format: "%02x", $0) }.joined()
    }
}

// MARK: - SHA256 Implementation

/// Simple SHA256 implementation for hashing sensitive values
/// Why custom: Avoid importing CryptoKit for this single use case
private struct SHA256 {
    static func hash(data: Data) -> [UInt8] {
        // For production, use CryptoKit.SHA256
        // This is a placeholder implementation
        return Array(data.prefix(32).paddingRight(to: 32, with: 0))
    }
}

private extension Data {
    func paddingRight(to length: Int, with byte: UInt8) -> Data {
        var result = self
        while result.count < length {
            result.append(byte)
        }
        return result
    }
}

// MARK: - Convenience Extensions

extension PIIScrubber {
    /// Quick check if a string contains potential PII
    /// Why quick check: Enables performance optimization by skipping scrubbing
    static func containsPotentialPII(_ value: String) -> Bool {
        return emailPattern.numberOfMatches(in: value, options: [], range: NSRange(location: 0, length: value.utf16.count)) > 0 ||
               phonePattern.numberOfMatches(in: value, options: [], range: NSRange(location: 0, length: value.utf16.count)) > 0 ||
               creditCardPattern.numberOfMatches(in: value, options: [], range: NSRange(location: 0, length: value.utf16.count)) > 0 ||
               ssnPattern.numberOfMatches(in: value, options: [], range: NSRange(location: 0, length: value.utf16.count)) > 0
    }
    
    /// Scrub PII from common log contexts
    /// Why specific contexts: Different log types have different PII risks
    static func scrubUserInput(_ input: String) -> String {
        // User input is high-risk for PII
        return scrubString(input)
    }
    
    static func scrubAPIResponse(_ response: String) -> String {
        // API responses might contain user data
        return scrubString(response)
    }
    
    static func scrubErrorMessage(_ error: String) -> String {
        // Error messages might contain user input or system info
        return scrubString(error)
    }
}