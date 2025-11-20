# BantayBaha Flutter App - Refactoring Guide

This document outlines the clean architecture refactoring applied to the BantayBaha Flutter application.

## Architecture Overview

The application has been refactored following Clean Architecture principles with clear separation of concerns:

```
lib/
├── core/                    # Core utilities and shared code
│   ├── constants/           # App-wide constants
│   ├── errors/              # Error handling classes
│   ├── services/            # Core services (Auth, FCM, etc.)
│   ├── theme/               # Theme configuration
│   └── utils/                # Utility functions
├── data/                     # Data layer
│   ├── datasources/         # Data sources (Firebase, API)
│   ├── models/              # Data models
│   └── repositories/        # Repository implementations
├── domain/                   # Domain layer (optional, can use models)
│   ├── entities/            # Business entities
│   └── usecases/            # Business logic use cases
└── presentation/             # Presentation layer
    ├── screens/             # Screen widgets
    ├── widgets/             # Reusable widgets
    └── viewmodels/          # ViewModels for state management
```

## Key Changes

### 1. Core Layer (`lib/core/`)

- **Constants**: Moved to `core/constants/app_constants.dart`
- **Theme**: Centralized theme in `core/theme/`
- **Utils**: Organized utilities (location, date, text, water level, rain)
- **Services**: Core services (Auth, FCM, Notification, Routing)
- **Errors**: Failure classes for error handling

### 2. Data Layer (`lib/data/`)

- **Models**: Proper data models with factory constructors
  - `SensorModel`
  - `EvacuationCenterModel`
  - `FloodReportModel`
  - `WeatherModel`

- **Datasources**: Data access layer
  - `RealtimeDatabaseDataSource`
  - `FirestoreDataSource`
  - `WeatherDataSource`

- **Repositories**: Business logic abstraction
  - `SensorRepository`
  - `EvacuationCenterRepository`
  - `FloodReportRepository`
  - `WeatherRepository`
  - `UserRepository`

### 3. Presentation Layer (`lib/presentation/`)

- **ViewModels**: State management using ChangeNotifier
  - `HomeViewModel` - Manages home screen state

- **Screens**: Organized by feature
  - `auth/` - Authentication screens
  - `home/` - Home screen
  - `onboarding/` - Onboarding screen
  - `debug/` - Debug screens

- **Widgets**: Reusable UI components

## Migration Notes

### Import Updates

Old imports:
```dart
import 'constants.dart';
import 'services/auth_service.dart';
import 'utils/water_level_utils.dart';
```

New imports:
```dart
import 'core/constants/app_constants.dart';
import 'core/services/auth_service.dart';
import 'core/utils/water_level_utils.dart';
```

### Service Updates

- `AuthService` moved to `core/services/auth_service.dart`
- `FCMService` moved to `core/services/fcm_service.dart`
- `NotificationService` moved to `core/services/notification_service.dart`
- `RoutingService` moved to `core/services/routing_service.dart`

### Repository Pattern

Instead of directly accessing Firebase:
```dart
// Old
final sensors = await RealtimeDatabaseService.ref('sensors').get();

// New
final repository = SensorRepository();
final sensors = repository.getSensorsStream();
```

## Benefits

1. **Separation of Concerns**: Clear boundaries between layers
2. **Testability**: Each layer can be tested independently
3. **Maintainability**: Easier to locate and modify code
4. **Scalability**: Easy to add new features following the same pattern
5. **Reusability**: Shared utilities and widgets can be reused
6. **Type Safety**: Proper models instead of Map<String, dynamic>

## Next Steps

1. Complete migration of all screens to use ViewModels
2. Extract more reusable widgets
3. Add unit tests for repositories and viewmodels
4. Implement proper error handling with Result types
5. Add dependency injection for better testability

## File Mapping

| Old Location | New Location |
|-------------|-------------|
| `lib/constants.dart` | `lib/core/constants/app_constants.dart` |
| `lib/services/auth_service.dart` | `lib/core/services/auth_service.dart` |
| `lib/services/fcm_service.dart` | `lib/core/services/fcm_service.dart` |
| `lib/utils/water_level_utils.dart` | `lib/core/utils/water_level_utils.dart` |
| `lib/utils/rain_utils.dart` | `lib/core/utils/rain_utils.dart` |
| `lib/services/location_service.dart` | `lib/core/utils/location_utils.dart` |
| `lib/services/realtime_database_service.dart` | `lib/data/datasources/realtime_database_datasource.dart` |
| `lib/services/user_service.dart` | `lib/data/repositories/user_repository.dart` |
| `lib/services/firebase_reports_service.dart` | `lib/data/repositories/flood_report_repository.dart` |

## Notes

- All existing functionality is preserved
- The refactoring maintains backward compatibility where possible
- Some components may still reference old paths temporarily during migration
- The structure follows Flutter and Dart best practices

