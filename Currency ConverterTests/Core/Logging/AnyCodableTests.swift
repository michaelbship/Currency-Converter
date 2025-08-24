//
//  AnyCodableTests.swift
//  Currency ConverterTests
//
//  Tests for the AnyCodable encoding/decoding utility
//

import Testing
import Foundation
@testable import Currency_Converter

@Suite("AnyCodable Tests")
struct AnyCodableTests {
    
    // MARK: - Basic Type Encoding Tests
    
    @Test("Encodes nil value")
    func encodesNilValue() throws {
        let value = AnyCodable(nil as String?)
        let data = try JSONEncoder().encode(value)
        let json = String(data: data, encoding: .utf8)!
        
        #expect(json == "null", "Should encode nil as null")
    }
    
    @Test("Encodes boolean values")
    func encodesBooleanValues() throws {
        let trueValue = AnyCodable(true)
        let falseValue = AnyCodable(false)
        
        let trueData = try JSONEncoder().encode(trueValue)
        let falseData = try JSONEncoder().encode(falseValue)
        
        let trueJson = String(data: trueData, encoding: .utf8)!
        let falseJson = String(data: falseData, encoding: .utf8)!
        
        #expect(trueJson == "true")
        #expect(falseJson == "false")
    }
    
    @Test("Encodes integer values")
    func encodesIntegerValues() throws {
        let value = AnyCodable(42)
        let data = try JSONEncoder().encode(value)
        let json = String(data: data, encoding: .utf8)!
        
        #expect(json == "42", "Should encode integer as number")
    }
    
    @Test("Encodes double values")
    func encodesDoubleValues() throws {
        let value = AnyCodable(3.14159)
        let data = try JSONEncoder().encode(value)
        let json = String(data: data, encoding: .utf8)!
        
        #expect(json.contains("3.14159"), "Should encode double as decimal number")
    }
    
    @Test("Encodes string values")
    func encodesStringValues() throws {
        let value = AnyCodable("Hello, World!")
        let data = try JSONEncoder().encode(value)
        let json = String(data: data, encoding: .utf8)!
        
        #expect(json == "\"Hello, World!\"", "Should encode string with quotes")
    }
    
    // MARK: - Collection Encoding Tests
    
    @Test("Encodes array values")
    func encodesArrayValues() throws {
        let array = [AnyCodable(1), AnyCodable("test"), AnyCodable(true)]
        let value = AnyCodable(array)
        let data = try JSONEncoder().encode(value)
        let json = String(data: data, encoding: .utf8)!
        
        #expect(json.contains("["), "Should encode as array")
        #expect(json.contains("1"), "Should contain integer")
        #expect(json.contains("test"), "Should contain string")
        #expect(json.contains("true"), "Should contain boolean")
    }
    
    @Test("Encodes dictionary values")
    func encodesDictionaryValues() throws {
        let dict = [
            "number": AnyCodable(42),
            "string": AnyCodable("test"),
            "boolean": AnyCodable(false)
        ]
        let value = AnyCodable(dict)
        let data = try JSONEncoder().encode(value)
        let json = String(data: data, encoding: .utf8)!
        
        #expect(json.contains("{"), "Should encode as object")
        #expect(json.contains("\"number\""), "Should contain key")
        #expect(json.contains("42"), "Should contain number value")
        #expect(json.contains("\"string\""), "Should contain string key")
        #expect(json.contains("\"test\""), "Should contain string value")
    }
    
    // MARK: - Decoding Tests
    
    @Test("Decodes nil value")
    func decodesNilValue() throws {
        let json = "null"
        let data = json.data(using: .utf8)!
        let decoded = try JSONDecoder().decode(AnyCodable.self, from: data)
        
        #expect(decoded.value is Void, "Should decode null as Void")
    }
    
    @Test("Decodes boolean values")
    func decodesBooleanValues() throws {
        let trueJson = "true"
        let falseJson = "false"
        
        let trueData = trueJson.data(using: .utf8)!
        let falseData = falseJson.data(using: .utf8)!
        
        let trueDecoded = try JSONDecoder().decode(AnyCodable.self, from: trueData)
        let falseDecoded = try JSONDecoder().decode(AnyCodable.self, from: falseData)
        
        #expect(trueDecoded.value as? Bool == true)
        #expect(falseDecoded.value as? Bool == false)
    }
    
    @Test("Decodes integer values")
    func decodesIntegerValues() throws {
        let json = "42"
        let data = json.data(using: .utf8)!
        let decoded = try JSONDecoder().decode(AnyCodable.self, from: data)
        
        #expect(decoded.value as? Int == 42)
    }
    
    @Test("Decodes double values")
    func decodesDoubleValues() throws {
        let json = "3.14159"
        let data = json.data(using: .utf8)!
        let decoded = try JSONDecoder().decode(AnyCodable.self, from: data)
        
        let doubleValue = decoded.value as? Double
        #expect(doubleValue != nil)
        #expect(abs(doubleValue! - 3.14159) < 0.00001)
    }
    
    @Test("Decodes string values")
    func decodesStringValues() throws {
        let json = "\"Hello, World!\""
        let data = json.data(using: .utf8)!
        let decoded = try JSONDecoder().decode(AnyCodable.self, from: data)
        
        #expect(decoded.value as? String == "Hello, World!")
    }
    
    // MARK: - Round-trip Tests
    
    @Test("Round-trips complex nested structure")
    func roundTripsComplexStructure() throws {
        let original = [
            "metadata": AnyCodable([
                "user_id": AnyCodable("12345"),
                "session": AnyCodable([
                    "id": AnyCodable("session-abc"),
                    "duration": AnyCodable(300.5),
                    "events": AnyCodable([
                        AnyCodable("login"),
                        AnyCodable("conversion"),
                        AnyCodable("logout")
                    ])
                ])
            ]),
            "timestamp": AnyCodable(1234567890),
            "success": AnyCodable(true)
        ]
        
        let value = AnyCodable(original)
        
        // Encode
        let encoded = try JSONEncoder().encode(value)
        
        // Decode
        let decoded = try JSONDecoder().decode(AnyCodable.self, from: encoded)
        
        // Verify structure
        guard let decodedDict = decoded.value as? [String: Any] else {
            Issue.record("Should decode as dictionary")
            return
        }
        
        #expect(decodedDict["timestamp"] as? Int == 1234567890)
        #expect(decodedDict["success"] as? Bool == true)
        
        guard let metadata = decodedDict["metadata"] as? [String: Any] else {
            Issue.record("Should have metadata")
            return
        }
        
        #expect(metadata["user_id"] as? String == "12345")
    }
    
    // MARK: - Error Cases
    
    @Test("Handles unsupported types gracefully")
    func handlesUnsupportedTypes() {
        // Create an unsupported type
        struct UnsupportedType {}
        let unsupported = UnsupportedType()
        let value = AnyCodable(unsupported)
        
        // Should throw encoding error
        #expect(throws: EncodingError.self) {
            try JSONEncoder().encode(value)
        }
    }
    
    // MARK: - Equality Tests
    
    @Test("Compares equal values correctly")
    func comparesEqualValues() {
        let value1 = AnyCodable(42)
        let value2 = AnyCodable(42)
        
        #expect(value1 == value2, "Equal values should be equal")
    }
    
    @Test("Compares different values correctly")
    func comparesDifferentValues() {
        let value1 = AnyCodable(42)
        let value2 = AnyCodable(43)
        
        #expect(value1 != value2, "Different values should not be equal")
    }
    
    @Test("Compares different types correctly")
    func comparesDifferentTypes() {
        let value1 = AnyCodable(42)
        let value2 = AnyCodable("42")
        
        #expect(value1 != value2, "Different types should not be equal")
    }
    
    // MARK: - String Representation Tests
    
    @Test("Provides readable description")
    func providesReadableDescription() {
        let value = AnyCodable(42)
        let description = value.description
        
        #expect(description.contains("42"), "Description should contain the value")
    }
    
    @Test("Provides debug description for strings")
    func providesDebugDescriptionForStrings() {
        let value = AnyCodable("test")
        let debugDescription = value.debugDescription
        
        #expect(debugDescription.contains("\"test\""), "Debug description should quote strings")
    }
}