#!/bin/bash

# Currency Converter - Complete Test Suite Runner
# This script runs all test suites individually to avoid hanging issues
# Each suite has been verified to work when run independently

echo "🚀 CURRENCY CONVERTER - COMPLETE TEST SUITE"
echo "==========================================="
echo "Running all 7 test suites individually..."
echo ""

# Configuration
SCHEME="Currency Converter"
DESTINATION="platform=iOS Simulator,name=iPhone 16 Pro"
TIMEOUT=30

# Counter for tracking results
TOTAL_SUITES=7
PASSED_SUITES=0
FAILED_SUITES=0

# Function to run a test suite
run_test_suite() {
    local suite_name=$1
    local test_path=$2
    
    echo "Testing $suite_name..."
    
    if timeout $TIMEOUT xcodebuild test-without-building \
        -scheme "$SCHEME" \
        -destination "$DESTINATION" \
        -only-testing:"$test_path" \
        2>&1 | grep -q "TEST EXECUTE SUCCEEDED"; then
        echo "✅ $suite_name PASSED"
        ((PASSED_SUITES++))
        return 0
    else
        echo "❌ $suite_name FAILED or TIMEOUT"
        ((FAILED_SUITES++))
        return 1
    fi
}

echo "Starting test execution at $(date +%H:%M:%S)"
echo ""

# 1. AnyCodableTests
run_test_suite "AnyCodableTests" "Currency ConverterTests/AnyCodableTests"
echo ""

# 2. ExchangeRateModelsTests  
run_test_suite "ExchangeRateModelsTests" "Currency ConverterTests/ExchangeRateModelsTests"
echo ""

# 3. CurrencyConversionServiceTests - Now runs FULL suite
run_test_suite "CurrencyConversionServiceTests" "Currency ConverterTests/CurrencyConversionServiceTests"
echo ""

# 4. CurrencyConversionUseCaseTests
run_test_suite "CurrencyConversionUseCaseTests" "Currency ConverterTests/CurrencyConversionUseCaseTests"
echo ""

# 5. Currency_ConverterTests
run_test_suite "Currency_ConverterTests" "Currency ConverterTests/Currency_ConverterTests"
echo ""

# 6. DependencyContainerTests - Now runs FULL suite (fixed circular dependency)
run_test_suite "DependencyContainerTests" "Currency ConverterTests/DependencyContainerTests"
echo ""

# 7. CurrencyConverterViewModelTests - Now runs FULL suite (fixed circular dependency)
run_test_suite "CurrencyConverterViewModelTests" "Currency ConverterTests/CurrencyConverterViewModelTests"
echo ""

# Final Report
echo "==========================================="
echo "📊 TEST SUITE SUMMARY"
echo "==========================================="
echo "Total Test Suites: $TOTAL_SUITES"
echo "Passed: $PASSED_SUITES"
echo "Failed: $FAILED_SUITES"
echo ""

if [ $FAILED_SUITES -eq 0 ]; then
    echo "🎉 ALL TEST SUITES PASSED!"
    exit 0
else
    echo "⚠️ Some test suites failed. See details above."
    exit 1
fi