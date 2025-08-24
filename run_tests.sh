#!/bin/bash

echo "🚀 Starting Currency Converter Tests..."
echo "================================"

# Clean build folder
echo "🧹 Cleaning build directory..."
rm -rf build/

# Build for testing
echo "🔨 Building for testing..."
xcodebuild build-for-testing \
  -scheme "Currency Converter" \
  -destination "platform=iOS Simulator,name=iPhone 16" \
  -derivedDataPath ./build \
  -quiet

if [ $? -ne 0 ]; then
    echo "❌ Build failed"
    exit 1
fi

echo "✅ Build succeeded"
echo ""

# Run tests with progress output
echo "🧪 Running tests..."
echo "================================"

xcodebuild test-without-building \
  -scheme "Currency Converter" \
  -destination "platform=iOS Simulator,name=iPhone 16" \
  -derivedDataPath ./build \
  -only-testing "Currency ConverterTests" \
  2>&1 | while IFS= read -r line; do
    # Filter and format output for readability
    if [[ $line == *"Test Suite"* ]]; then
        echo "📦 $line"
    elif [[ $line == *"passed"* ]]; then
        echo "✅ $line"
    elif [[ $line == *"failed"* ]]; then
        echo "❌ $line"
    elif [[ $line == *"error"* ]]; then
        echo "⚠️ $line"
    elif [[ $line == *"started"* ]]; then
        echo "▶️ $line"
    elif [[ $line == *". ("* ]] && [[ $line == *"seconds)"* ]]; then
        # This captures individual test results
        echo "  📝 $line"
    fi
done

echo ""
echo "================================"
echo "🏁 Test run complete!"