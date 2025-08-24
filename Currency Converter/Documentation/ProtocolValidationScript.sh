#!/bin/bash

# Protocol Method Validation Script
# Why this script: Systematically checks that all protocol method calls match protocol definitions
# Prevents build errors from missing protocol methods

echo "🔍 Checking protocol method mismatches..."

# Define protocol types and their files
declare -A PROTOCOL_FILES=(
    ["ConfigurationProviderProtocol"]="Currency Converter/Core/Protocols/ExchangeRateProviderProtocol.swift"
    ["ExchangeRateProviderProtocol"]="Currency Converter/Core/Protocols/ExchangeRateProviderProtocol.swift"
    ["CacheProviderProtocol"]="Currency Converter/Core/Protocols/ExchangeRateProviderProtocol.swift"
    ["NetworkProviderProtocol"]="Currency Converter/Core/Protocols/ExchangeRateProviderProtocol.swift"
    ["CurrencyConversionProtocol"]="Currency Converter/Core/Protocols/ExchangeRateProviderProtocol.swift"
    ["AnalyticsProviderProtocol"]="Currency Converter/Core/Protocols/ExchangeRateProviderProtocol.swift"
)

# Function to extract method names from protocol
extract_protocol_methods() {
    local protocol_name=$1
    local file_path=$2
    
    # Extract method signatures between the protocol definition and the next protocol/struct/class
    awk "/protocol ${protocol_name}/,/^(protocol|struct|class|enum)/ {
        if (/func [a-zA-Z_][a-zA-Z0-9_]*\(/) {
            match(\$0, /func ([a-zA-Z_][a-zA-Z0-9_]*)\(/, arr)
            if (arr[1]) print arr[1]
        }
    }" "$file_path"
}

# Function to find method calls on protocol instances
find_method_calls() {
    local variable_pattern=$1
    
    # Find all method calls on variables that match the pattern
    grep -r "${variable_pattern}\." "Currency Converter/Core" | 
    grep -E "\.[a-zA-Z_][a-zA-Z0-9_]*\(" |
    sed -E "s/.*${variable_pattern}\.([a-zA-Z_][a-zA-Z0-9_]*)\(.*/\1/" |
    sort -u
}

# Check each protocol
for protocol_name in "${!PROTOCOL_FILES[@]}"; do
    file_path="${PROTOCOL_FILES[$protocol_name]}"
    
    echo "📋 Checking $protocol_name..."
    
    # Extract defined methods
    defined_methods=$(extract_protocol_methods "$protocol_name" "$file_path")
    
    # Common variable names for this protocol type
    case $protocol_name in
        "ConfigurationProviderProtocol")
            variable_patterns=("configuration")
            ;;
        "ExchangeRateProviderProtocol")
            variable_patterns=("exchangeRateProvider" "provider")
            ;;
        "CacheProviderProtocol")
            variable_patterns=("cacheProvider" "cache")
            ;;
        "NetworkProviderProtocol")
            variable_patterns=("networkProvider" "network")
            ;;
        "CurrencyConversionProtocol")
            variable_patterns=("currencyConverter" "converter")
            ;;
        "AnalyticsProviderProtocol")
            variable_patterns=("analyticsProvider" "analytics")
            ;;
    esac
    
    # Check each variable pattern
    for pattern in "${variable_patterns[@]}"; do
        called_methods=$(find_method_calls "$pattern")
        
        if [ -n "$called_methods" ]; then
            echo "  📞 Methods called on $pattern:"
            echo "$called_methods" | sed 's/^/    /'
            
            echo "  ✅ Methods defined in protocol:"
            echo "$defined_methods" | sed 's/^/    /'
            
            # Find missing methods
            missing_methods=$(comm -23 <(echo "$called_methods" | sort) <(echo "$defined_methods" | sort))
            
            if [ -n "$missing_methods" ]; then
                echo "  ❌ MISSING METHODS in $protocol_name:"
                echo "$missing_methods" | sed 's/^/    /'
                echo ""
            else
                echo "  ✅ All methods found in protocol"
                echo ""
            fi
        fi
    done
done

echo "🏁 Protocol validation complete!"