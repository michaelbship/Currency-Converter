#!/usr/bin/env python3

import os
import re
import sys
from pathlib import Path

def find_swift_files(project_path):
    """Find all Swift files in the project"""
    swift_files = []
    for root, dirs, files in os.walk(project_path):
        # Skip build directories
        if 'build' in root or '.git' in root:
            continue
        for file in files:
            if file.endswith('.swift'):
                swift_files.append(os.path.join(root, file))
    return swift_files

def extract_protocol_methods(file_path, protocol_name):
    """Extract method names from a protocol definition"""
    try:
        with open(file_path, 'r') as f:
            content = f.read()
        
        # Find protocol block
        pattern = rf'protocol\s+{protocol_name}.*?\{{(.*?)\n\}}'
        match = re.search(pattern, content, re.DOTALL)
        if not match:
            return set()
        
        protocol_content = match.group(1)
        
        # Extract method names
        method_pattern = r'func\s+([a-zA-Z_][a-zA-Z0-9_]*)\s*\('
        methods = re.findall(method_pattern, protocol_content)
        return set(methods)
    except Exception:
        return set()

def extract_method_calls(file_path, variable_patterns):
    """Extract method calls on specific variables"""
    try:
        with open(file_path, 'r') as f:
            lines = f.readlines()
        
        calls = []
        for line_num, line in enumerate(lines, 1):
            for var_pattern in variable_patterns:
                # Match pattern like "configuration.methodName("
                pattern = rf'{var_pattern}\.([a-zA-Z_][a-zA-Z0-9_]*)\s*\('
                matches = re.findall(pattern, line)
                for method in matches:
                    calls.append({
                        'method': method,
                        'line': line_num,
                        'file': file_path
                    })
        return calls
    except Exception:
        return []

def check_missing_imports(file_path):
    """Check for missing imports"""
    try:
        with open(file_path, 'r') as f:
            content = f.read()
        
        issues = []
        
        # Check for common missing imports
        import_checks = [
            ('@Published', 'Combine'),
            ('ObservableObject', 'Combine'),
            ('URLSession', 'Foundation'),
            ('Date', 'Foundation'),
            ('Decimal', 'Foundation'),
            ('CurrentValueSubject', 'Combine'),
            ('AnyCancellable', 'Combine')
        ]
        
        # Extract existing imports
        imports = re.findall(r'import\s+(\w+)', content)
        
        for usage, required_import in import_checks:
            if usage in content and required_import not in imports:
                issues.append(f"Missing import {required_import} (needed for {usage})")
        
        return issues
    except Exception:
        return []

def check_duplicate_declarations(swift_files):
    """Check for duplicate type declarations"""
    declarations = {}
    
    for file_path in swift_files:
        try:
            with open(file_path, 'r') as f:
                content = f.read()
            
            # Look for type declarations
            patterns = [
                r'struct\s+([A-Z][a-zA-Z0-9_]*)',
                r'class\s+([A-Z][a-zA-Z0-9_]*)',
                r'enum\s+([A-Z][a-zA-Z0-9_]*)',
                r'protocol\s+([A-Z][a-zA-Z0-9_]*)'
            ]
            
            for pattern in patterns:
                matches = re.findall(pattern, content)
                for match in matches:
                    # Skip common nested types that can appear in multiple files
                    if match in ['CodingKeys', 'Error', 'Result']:
                        continue
                    if match not in declarations:
                        declarations[match] = []
                    declarations[match].append(file_path)
        except Exception:
            continue
    
    duplicates = []
    for name, files in declarations.items():
        if len(files) > 1:
            duplicates.append((name, files))
    
    return duplicates

def main():
    project_path = sys.argv[1] if len(sys.argv) > 1 else "."
    project_path = os.path.abspath(project_path)
    
    print("🔍 Quick Build Validation")
    print("=" * 50)
    
    swift_files = find_swift_files(project_path)
    print(f"Found {len(swift_files)} Swift files")
    
    errors = []
    
    # 1. Check protocol method mismatches
    print("\n📋 Checking protocol methods...")
    
    protocol_file = os.path.join(project_path, "Currency Converter/Core/Protocols/ExchangeRateProviderProtocol.swift")
    
    protocol_checks = [
        ("ConfigurationProviderProtocol", ["configuration"]),
        ("ExchangeRateProviderProtocol", ["exchangeRateProvider"]),
        ("CacheProviderProtocol", ["cacheProvider"]),
        ("NetworkProviderProtocol", ["networkProvider"]),
        ("CurrencyConversionProtocol", ["currencyConverter"]),
        ("AnalyticsProviderProtocol", ["analyticsProvider"])
    ]
    
    for protocol_name, var_patterns in protocol_checks:
        defined_methods = extract_protocol_methods(protocol_file, protocol_name)
        
        for swift_file in swift_files:
            calls = extract_method_calls(swift_file, var_patterns)
            
            for call in calls:
                if call['method'] not in defined_methods and defined_methods:
                    errors.append(f"{call['file']}:{call['line']} - Method '{call['method']}' not found in protocol '{protocol_name}'")
    
    # 2. Check missing imports
    print("📦 Checking imports...")
    for swift_file in swift_files:
        import_issues = check_missing_imports(swift_file)
        for issue in import_issues:
            errors.append(f"{swift_file} - {issue}")
    
    # 3. Check duplicates
    print("🔍 Checking duplicates...")
    duplicates = check_duplicate_declarations(swift_files)
    for name, files in duplicates:
        for file in files:
            others = [f for f in files if f != file]
            if others:
                errors.append(f"{file} - Duplicate declaration of '{name}' (also in: {', '.join(others)})")
    
    # 4. Check for duplicate methods within files
    print("🔍 Checking duplicate methods within files...")
    for swift_file in swift_files:
        duplicate_methods = check_duplicate_methods_in_file(swift_file)
        for method, count in duplicate_methods.items():
            if count > 1:
                errors.append(f"{swift_file} - Duplicate method '{method}' declared {count} times")
    
    # 5. Check protocol conformance
    print("🎭 Checking protocol conformance...")
    conformance_issues = check_protocol_conformance(swift_files)
    for issue in conformance_issues:
        errors.append(issue)
    
    # Report results
    print("\n" + "=" * 50)
    print("📊 RESULTS")
    print("=" * 50)
    
    if not errors:
        print("✅ No issues found! Build should succeed.")
        sys.exit(0)
    else:
        print(f"❌ Found {len(errors)} issues:")
        for error in errors:
            print(f"  {error}")
        print("\n🔧 Fix these issues before building!")
        sys.exit(1)

def check_duplicate_methods_in_file(file_path):
    """Check for duplicate method declarations within a single file"""
    try:
        with open(file_path, 'r') as f:
            content = f.read()
        
        # Extract method names
        method_pattern = r'func\s+([a-zA-Z_][a-zA-Z0-9_]*)\s*\('
        methods = re.findall(method_pattern, content)
        
        # Count occurrences
        method_counts = {}
        for method in methods:
            method_counts[method] = method_counts.get(method, 0) + 1
        
        return {method: count for method, count in method_counts.items() if count > 1}
    except Exception:
        return {}

def check_protocol_conformance(swift_files):
    """Check basic protocol conformance issues"""
    issues = []
    
    # Find protocol conformance declarations
    for file_path in swift_files:
        try:
            with open(file_path, 'r') as f:
                content = f.read()
            
            # Look for class/struct conforming to protocols
            conformance_pattern = r'(class|struct)\s+([A-Za-z0-9_]+).*?:\s*([A-Za-z0-9_, ]+)'
            matches = re.findall(conformance_pattern, content)
            
            for match in matches:
                type_kind, type_name, protocols = match
                protocol_list = [p.strip() for p in protocols.split(',')]
                
                # Check if it's one of our custom protocols
                custom_protocols = [
                    'ConfigurationProviderProtocol',
                    'ExchangeRateProviderProtocol',
                    'CacheProviderProtocol',
                    'NetworkProviderProtocol',
                    'CurrencyConversionProtocol',
                    'AnalyticsProviderProtocol'
                ]
                
                for protocol in protocol_list:
                    if protocol in custom_protocols:
                        # Check if all required methods are implemented
                        # This is a simplified check - real implementation would need AST parsing
                        if 'ConfigurationProviderProtocol' in protocol:
                            required_methods = [
                                'getExchangeRateURL', 'getAPIKey', 'getCacheExpiryDuration',
                                'getNetworkTimeout', 'isFeatureEnabled', 'shouldUseInternalServer',
                                'getAnalyticsProvider', 'validateConfiguration'
                            ]
                            
                            for method in required_methods:
                                if f'func {method}' not in content:
                                    issues.append(f"{file_path} - Missing required method '{method}' for protocol '{protocol}'")
        
        except Exception:
            continue
    
    return issues

if __name__ == "__main__":
    main()