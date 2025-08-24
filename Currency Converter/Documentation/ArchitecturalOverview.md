# Currency Converter iOS App - Architectural Overview

## Table of Contents
1. [Architecture Goals](#architecture-goals)
2. [Modular Design](#modular-design)
3. [Layer Architecture](#layer-architecture)
4. [Dependency Injection](#dependency-injection)
5. [Testing Strategy](#testing-strategy)
6. [Migration Strategy](#migration-strategy)
7. [Configuration Management](#configuration-management)
8. [API Provider Swapping](#api-provider-swapping)
9. [Code Organization](#code-organization)

## Architecture Goals

### Why This Architecture Was Chosen

This modular architecture was designed with the following principles in mind:

1. **Testability**: Every component can be tested in isolation using dependency injection
2. **Flexibility**: Easy to swap implementations (API providers, cache strategies, etc.)
3. **Maintainability**: Clear separation of concerns and well-defined boundaries
4. **Scalability**: Can grow to support multiple API providers, complex business logic, etc.
5. **Migration Safety**: Gradual migration from legacy to new architecture without breaking changes

### Key Benefits

- **Easy API Provider Switching**: Swap between external APIs and internal servers with configuration changes
- **Comprehensive Testing**: Mock any dependency for unit testing
- **Environment Configuration**: Different settings for dev/staging/production
- **Offline Functionality**: Robust caching and offline-aware design
- **Analytics Integration**: Pluggable analytics providers
- **Feature Flags**: Enable/disable features without app store updates

## Modular Design

### Core Modules

```
Core/
├── Protocols/              # Protocol definitions for dependency injection
├── Configuration/          # Centralized configuration management
├── Domain/                 # Business logic and use cases
│   ├── UseCases/          # Business use cases
│   └── Services/          # Domain services
├── Data/                   # Data access layer
│   ├── Repositories/      # Repository pattern implementations
│   └── Cache/             # Caching strategies
├── Network/               # Networking abstraction
├── DependencyInjection/   # Dependency container
└── Adapters/              # Legacy system adapters
```

### Why Each Module Exists

#### Protocols (`Core/Protocols/`)
- **Purpose**: Define contracts for all major components
- **Why**: Enables dependency injection, testing, and swapping implementations
- **Key Files**:
  - `ExchangeRateProviderProtocol.swift`: Defines how exchange rate data is provided
  - Contains protocols for cache, network, configuration, analytics

#### Configuration (`Core/Configuration/`)
- **Purpose**: Centralized configuration management
- **Why**: Environment-specific settings, feature flags, API endpoints
- **Key Files**:
  - `AppConfiguration.swift`: Main configuration provider
  - `Configuration.plist`: Environment-specific settings

#### Domain (`Core/Domain/`)
- **Purpose**: Business logic isolated from data sources and UI
- **Why**: Pure business logic can be tested independently
- **Key Files**:
  - `CurrencyConversionUseCase.swift`: Main business logic orchestrator
  - `CurrencyConversionService.swift`: Core conversion algorithms

#### Data (`Core/Data/`)
- **Purpose**: Data access and caching strategies
- **Why**: Abstracts data sources, enables offline functionality
- **Key Files**:
  - `ExchangeRateRepository.swift`: Manages data from multiple sources
  - `CacheProvider.swift`: Multiple caching implementations

#### Network (`Core/Network/`)
- **Purpose**: Network abstraction layer
- **Why**: Enables testing with mock network, different HTTP clients
- **Key Files**:
  - `NetworkProvider.swift`: URLSession wrapper with error handling

#### DependencyInjection (`Core/DependencyInjection/`)
- **Purpose**: Centralized dependency management
- **Why**: Loose coupling, easy testing, runtime configuration
- **Key Files**:
  - `DependencyContainer.swift`: Main dependency container

## Layer Architecture

### Clean Architecture Principles

```
┌─────────────────────────────────────┐
│            Presentation             │  ← SwiftUI Views
│         (Views, ViewModels)         │
├─────────────────────────────────────┤
│             Use Cases               │  ← Business Logic
│        (Domain Services)            │
├─────────────────────────────────────┤
│            Repositories             │  ← Data Access
│         (Data Sources)              │
├─────────────────────────────────────┤
│          Infrastructure             │  ← External APIs,
│      (Network, Cache, Config)       │    Cache, Configuration
└─────────────────────────────────────┘
```

### Layer Responsibilities

#### Presentation Layer
- **What**: SwiftUI views and ViewModels
- **Responsibilities**: User interface, user input handling, state management
- **Dependencies**: Use Cases only (not repositories or infrastructure directly)
- **Why**: UI should only know about business logic, not data sources

#### Use Case Layer (Domain)
- **What**: Business logic orchestrators
- **Responsibilities**: Currency conversion, validation, business rules
- **Dependencies**: Domain services, repositories (via protocols)
- **Why**: Business logic isolated from UI and data sources

#### Repository Layer (Data)
- **What**: Data access abstractions
- **Responsibilities**: Coordinate between cache, network, and business logic
- **Dependencies**: Infrastructure components (cache, network)
- **Why**: Business logic doesn't need to know about data source details

#### Infrastructure Layer
- **What**: External concerns (network, cache, configuration)
- **Responsibilities**: HTTP requests, data persistence, environment configuration
- **Dependencies**: System frameworks only
- **Why**: Lowest level, no dependencies on business logic

## Dependency Injection

### Container Pattern

The `DependencyContainer` provides centralized dependency management:

```swift
// Example usage
let container = DependencyContainer.shared
let viewModel = container.createCurrencyConverterViewModel()
```

### Why Dependency Injection

1. **Testing**: Inject mock dependencies for unit tests
2. **Flexibility**: Swap implementations at runtime
3. **Configuration**: Different dependencies for different environments
4. **Loose Coupling**: Components don't create their own dependencies

### Singleton vs Factory

- **Singletons**: Used for stateless services (CurrencyConversionService)
- **Factories**: Used for components that need fresh instances (ViewModels)

### Testing Support

```swift
// Example test setup
let container = DependencyContainer.shared
container.registerMock(NetworkProviderProtocol.self, instance: mockNetwork)
let viewModel = container.createCurrencyConverterViewModel()
```

## Testing Strategy

### Testable Components

Every major component is testable through dependency injection:

1. **CurrencyConversionUseCase**: Test business logic with mock data sources
2. **ExchangeRateRepository**: Test data access with mock network and cache
3. **NetworkProvider**: Test network logic with mock responses
4. **CacheProvider**: Test caching strategies with temporary storage
5. **CurrencyConverterViewModel**: Test UI logic with mock use cases

### Mock Implementations

- **MockNetworkProvider**: Simulates network responses and failures
- **MemoryCacheProvider**: In-memory cache for fast testing
- **NoOpAnalyticsProvider**: Disables analytics during testing

### Test Categories

1. **Unit Tests**: Test individual components in isolation
2. **Integration Tests**: Test component interactions
3. **UI Tests**: Test complete user workflows
4. **Performance Tests**: Test under load and poor network conditions

## Migration Strategy

### Complete Migration Approach

The entire codebase has been migrated to the new modular architecture:

1. **✅ Complete**: All components now use dependency injection
2. **✅ Complete**: Legacy dual implementations removed
3. **✅ Complete**: Clean separation of concerns implemented
4. **✅ Complete**: Comprehensive testing support in place

### Dependency Injection

All components now use dependency injection by default:

```swift
// ViewModels automatically get dependencies from container
let viewModel = CurrencyConverterViewModel()

// Or inject specific dependencies for testing
let viewModel = CurrencyConverterViewModel(
    conversionUseCase: mockUseCase,
    analyticsProvider: mockAnalytics
)
```

### Configuration Management

The new architecture is enabled everywhere:

```xml
<key>FEATURE_USE_NEW_ARCHITECTURE</key>
<string>true</string> <!-- New architecture is default -->
```

## Configuration Management

### Environment-Specific Configuration

Different settings for different environments:

- **Development**: Short cache, verbose logging, new architecture enabled
- **Staging**: Production-like settings with internal APIs
- **Production**: Optimized for performance and user experience

### Configuration Sources (Priority Order)

1. **Environment Variables**: Highest priority (CI/CD, Docker)
2. **Info.plist**: Build-time configuration
3. **Configuration.plist**: Default configuration
4. **Hardcoded Defaults**: Fallback values

### Feature Flags

Enable/disable features without app updates:

- `USE_INTERNAL_SERVER`: Switch between external and internal APIs
- `ANALYTICS_ENABLED`: Enable/disable analytics tracking
- `OFFLINE_MODE`: Enable offline functionality
- `USE_NEW_ARCHITECTURE`: Enable new modular architecture

## API Provider Swapping

### Flexible API Integration

The architecture makes it easy to swap API providers:

### Configuration-Based Switching

```xml
<!-- Use external API -->
<key>FEATURE_USE_INTERNAL_SERVER</key>
<string>false</string>

<!-- Use internal server -->
<key>FEATURE_USE_INTERNAL_SERVER</key>
<string>true</string>
<key>INTERNAL_SERVER_URL</key>
<string>https://api.yourcompany.com</string>
```

### Multiple API Support

The repository can handle multiple API formats:

```swift
if configuration.shouldUseInternalServer() {
    return try parseInternalServerResponse(data)
} else {
    return try parseExternalAPIResponse(data)
}
```

### Fallback Strategy

If primary API fails:
1. Try cached data
2. Try fallback API endpoints
3. Use offline/static data as last resort

### API Key Management

Secure API key handling:

- **Development**: API keys in configuration files
- **Production**: API keys from environment variables
- **CI/CD**: Secure key injection during build

## Code Organization

### File Structure

```
Currency Converter/
├── Views/                  # SwiftUI views
├── ViewModels/            # Presentation logic
├── Services/              # Legacy services (being migrated)
├── Models/                # Data models
├── Core/                  # New modular architecture
│   ├── Protocols/
│   ├── Configuration/
│   ├── Domain/
│   ├── Data/
│   ├── Network/
│   ├── DependencyInjection/
│   └── Adapters/
├── Documentation/         # Architecture documentation
└── Configuration.plist    # Environment configuration
```

### Naming Conventions

- **Protocols**: End with `Protocol` (e.g., `ExchangeRateProviderProtocol`)
- **Services**: End with `Service` (e.g., `CurrencyConversionService`)
- **Use Cases**: End with `UseCase` (e.g., `CurrencyConversionUseCase`)
- **Repositories**: End with `Repository` (e.g., `ExchangeRateRepository`)
- **Providers**: End with `Provider` (e.g., `NetworkProvider`)

### Import Guidelines

- **Foundation**: For basic Swift types and utilities
- **Combine**: For reactive programming
- **SwiftUI**: Only in View files
- **Core Data**: Only in persistence-related files

### Code Comments

Every architectural decision includes "Why" comments explaining:
- Why this approach was chosen
- Why this component exists
- Why this pattern is used
- Why this abstraction is needed

### Error Handling

Comprehensive error handling strategy:
- **Network Errors**: Specific error types with user-friendly messages
- **Conversion Errors**: Business logic errors with clear explanations
- **Cache Errors**: Graceful fallback when cache operations fail
- **Configuration Errors**: Validation with helpful error messages

## Future Enhancements

### Planned Improvements

1. **Analytics Integration**: Full Firebase/Mixpanel integration
2. **Premium Features**: Subscription-based feature unlocking
3. **Real-time Rates**: WebSocket integration for live updates
4. **Offline First**: Complete offline functionality with sync
5. **Multi-language**: Localization support
6. **Accessibility**: Enhanced accessibility features

### Architectural Evolution

The modular architecture supports these enhancements:
- New features as separate modules
- A/B testing through feature flags
- Gradual rollout of new functionality
- Easy integration of third-party services

## Conclusion

This modular architecture provides a solid foundation for the Currency Converter app that is:

- **Testable**: Every component can be tested in isolation
- **Flexible**: Easy to swap implementations and add features
- **Maintainable**: Clear separation of concerns and documentation
- **Scalable**: Can grow to support complex requirements
- **Production-Ready**: Robust error handling and offline support

The gradual migration strategy ensures that new architecture can be adopted safely without disrupting existing functionality, while providing immediate benefits for testing and future development.