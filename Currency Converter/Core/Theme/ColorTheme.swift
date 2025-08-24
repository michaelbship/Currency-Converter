import SwiftUI

/// Centralized color theme for dark mode support
/// Why theme system: Ensures consistent colors across all views and proper dark mode adaptation
struct ColorTheme {
    
    // MARK: - Background Colors
    
    /// Primary background color that adapts to light/dark mode
    static let primaryBackground = Color(
        light: Color.white,
        dark: Color(.systemBackground)
    )
    
    /// Secondary background color for cards and containers
    static let secondaryBackground = Color(
        light: Color.white,
        dark: Color(.secondarySystemBackground)
    )
    
    /// Button background color (more visible in dark mode)
    static let buttonBackground = Color(
        light: Color.white,
        dark: Color(.tertiarySystemBackground)
    )
    
    /// Tertiary background for subtle containers
    static let tertiaryBackground = Color(
        light: Color.gray.opacity(0.05),
        dark: Color(.tertiarySystemBackground)
    )
    
    /// App background with subtle gradient
    static func appBackground(colorScheme: ColorScheme) -> LinearGradient {
        switch colorScheme {
        case .light:
            return LinearGradient(
                gradient: Gradient(colors: [Color.blue.opacity(0.05), Color.teal.opacity(0.05)]),
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        case .dark:
            return LinearGradient(
                gradient: Gradient(colors: [Color.blue.opacity(0.15), Color.teal.opacity(0.15)]),
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        @unknown default:
            return LinearGradient(
                gradient: Gradient(colors: [Color.blue.opacity(0.05), Color.teal.opacity(0.05)]),
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
    }
    
    // MARK: - Text Colors
    
    /// Primary text color
    static let primaryText = Color.primary
    
    /// Secondary text color
    static let secondaryText = Color.secondary
    
    /// Success text color
    static let successText = Color.green
    
    /// Error text color
    static let errorText = Color.red
    
    /// Warning text color
    static let warningText = Color.orange
    
    // MARK: - Action Colors
    
    /// Primary action button color (blue in light mode, light orange in dark mode)
    static let primaryAction = Color(
        light: Color.blue,
        dark: Color.orange.opacity(0.9)
    )
    
    /// Secondary action color
    static let secondaryAction = Color.gray
    
    /// Destructive action color
    static let destructiveAction = Color.red
    
    // MARK: - Border and Shadow Colors
    
    /// Border color that adapts to theme
    static let border = Color(
        light: Color.gray.opacity(0.2),
        dark: Color.gray.opacity(0.4)
    )
    
    /// Shadow color for elevation
    static func shadowColor(colorScheme: ColorScheme) -> Color {
        switch colorScheme {
        case .light:
            return Color.black.opacity(0.1)
        case .dark:
            return Color.black.opacity(0.3)
        @unknown default:
            return Color.black.opacity(0.1)
        }
    }
    
    // MARK: - Currency Converter Specific Colors
    
    /// From currency section color (blue in light, light orange in dark)
    static let fromCurrencyAccent = Color(
        light: Color.blue,
        dark: Color.orange.opacity(0.9)
    )
    
    /// To currency section color  
    static let toCurrencyAccent = Color.green
    
    /// Exchange rate highlight color
    static let exchangeRateHighlight = Color.orange
    
    /// Star/favorite indicator color
    static let favoriteColor = Color.yellow
    
    /// Input field border color
    static let inputBorder = Color(
        light: Color.gray.opacity(0.3),
        dark: Color.gray.opacity(0.6)
    )
    
    /// Input field background color
    static let inputBackground = Color(
        light: Color.white,
        dark: Color(.systemGray6)
    )
}

// MARK: - Color Extension for Light/Dark Mode

extension Color {
    /// Creates a color that adapts to light and dark mode
    /// - Parameters:
    ///   - light: Color for light mode
    ///   - dark: Color for dark mode
    init(light: Color, dark: Color) {
        self = Color(UIColor { traitCollection in
            switch traitCollection.userInterfaceStyle {
            case .dark:
                return UIColor(dark)
            default:
                return UIColor(light)
            }
        })
    }
}