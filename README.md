# slApp

Hands-free call control for motorcycle riders. Slap the back of your phone to silence or end incoming calls.

## Overview

slApp lets you manage incoming calls without touching the screen. When a call comes in, the app activates high-frequency sensor monitoring. A firm slap on the back of the phone triggers the configured action — silence the ringer, reject the call, or silence first then reject on a second slap. Designed for riders who need to keep both hands on the handlebars.

## Features

- **Slap gesture detection** — Multi-sensor fusion using accelerometer, gyroscope, and microphone
- **Three action modes** — Silence, End Call, or Silence-then-End (two-slap sequence)
- **Calibration system** — 6-slap calibration adapts detection thresholds to your slap strength
- **Rider mode** — Double-slap requirement prevents false triggers from road vibrations
- **Activity-aware detection** — Adjusts sensitivity based on whether you're stationary, walking, or riding
- **Manual threshold override** — Fine-tune per-level G-force thresholds directly
- **Boot persistence** — Service auto-restarts after device reboot
- **DND integration** — Uses Do Not Disturb policy for reliable ringer silencing
- **Dark and light themes** — Material 3 theming with adaptive color schemes

## Architecture

```
Flutter UI (Dart)
    │
    │  MethodChannel ('com.appeonbd.slapp/service')
    │
    ▼
Native Services (Kotlin)
    ├── SlapDetectionService      Foreground service, orchestrator
    ├── RobustSlapDetector        Primary detector with signal filtering
    ├── SlapDetector              Legacy detector with sensor fusion
    ├── SoundDetector             Microphone-based slap sound confirmation
    ├── ActivityDetector          Movement state classification
    ├── CalibrationDetector       Calibration mode sensor capture
    ├── CallController            Call silencing/ending with multi-method fallback
    ├── HapticUtils               Shared vibration feedback
    ├── BootReceiver              Restart service on boot
    └── PhoneStateReceiver        Backup call state listener
```

## Project Structure

```
lib/
├── main.dart                          App entry point
├── core/
│   ├── constants/                     Colors, spacing, legal texts
│   ├── services/                      Platform channel bridges
│   │   ├── slap_service.dart          Service state & control
│   │   └── calibration_service.dart   Calibration data management
│   └── theme/                         Material 3 theme config
├── features/
│   ├── home/                          Main screen with toggle & settings
│   │   ├── controllers/               ChangeNotifier state management
│   │   └── widgets/                   Extracted UI components
│   ├── settings/                      Settings, calibration, about, legal
│   │   └── widgets/                   Reusable settings tiles
│   ├── onboarding/                    First-launch flow with calibration
│   │   └── widgets/                   Terms acceptance page
│   ├── shell/                         Bottom navigation shell
│   └── splash/                        Splash screen
└── shared/widgets/                    Shared components (calibration, sliders)

android/app/src/main/kotlin/com/appeonbd/slapp/
├── MainActivity.kt                    Flutter activity + MethodChannel handlers
├── SlapDetectionService.kt            Foreground service orchestrator
├── RobustSlapDetector.kt              Signal-filtered slap detection
├── SlapDetector.kt                    Multi-sensor fusion detection
├── SoundDetector.kt                   Microphone spike detection
├── ActivityDetector.kt                Movement state classification
├── CalibrationDetector.kt             Calibration sensor capture
├── CallController.kt                  Call control with fallback methods
├── HapticUtils.kt                     Vibration utility
├── BootReceiver.kt                    Boot completed receiver
└── PhoneStateReceiver.kt              Phone state change receiver
```

## Tech Stack

| Layer | Technology |
|-------|-----------|
| UI | Flutter 3.38+, Dart 3.10+ |
| Native | Kotlin, Android SDK 31+ (target 35) |
| State | ChangeNotifier |
| Storage | SharedPreferences |
| Bridge | MethodChannel |

## Getting Started

### Prerequisites

- Flutter 3.38+
- Android SDK 31+ (Android 12)
- Physical Android device (sensors required — emulators won't work)

### Run

```bash
git clone <repo-url>
cd slapp
flutter pub get
flutter run
```

## Permissions

| Permission | Purpose |
|-----------|---------|
| `READ_PHONE_STATE` | Detect incoming calls |
| `ANSWER_PHONE_CALLS` | End/reject calls |
| `CALL_PHONE` | Call control fallback |
| `MODIFY_AUDIO_SETTINGS` | Ringer volume control |
| `ACCESS_NOTIFICATION_POLICY` | Do Not Disturb for silent mode |
| `FOREGROUND_SERVICE` | Background slap detection |
| `FOREGROUND_SERVICE_SPECIAL_USE` | Android 14+ foreground service compliance |
| `FOREGROUND_SERVICE_MICROPHONE` | Sound-based slap confirmation |
| `POST_NOTIFICATIONS` | Foreground service notification |
| `RECEIVE_BOOT_COMPLETED` | Auto-start after reboot |
| `HIGH_SAMPLING_RATE_SENSORS` | High-frequency accelerometer/gyroscope |
| `RECORD_AUDIO` | Microphone for slap sound detection |
| `VIBRATE` | Haptic feedback on slap detection |
| `REQUEST_IGNORE_BATTERY_OPTIMIZATIONS` | Reliable background operation |

## License

MIT License - see [LICENSE](LICENSE) for details.

## Author

**Arnab Ghosh** - [github.com/ags-arnab](https://github.com/ags-arnab)
