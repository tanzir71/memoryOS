# MemoryOS

An Android personal memory app that ties calls, messages, emails, meetings, orders and payments into threads you can look back on, and learns repeating cycles so it can tell you what is due next. Everything is worked out and stored on this phone only. There is no server, no account, and no cloud sync.

## What it does

- **Today**: A short headline for the day, open asks that need you (and what you are waiting on), upcoming bills/recharges/calls due in the next 7 days, and a grouped timeline of threads with set-aside notifications kept out of the way.
- **Threads**: Links calls, chats, emails, calendar events, orders and payments about the same thing using transparent rules. Every link shows why it was made, can be split out, and low-confidence links ask once before joining.
- **People**: Groups threads, open loops and monthly contact counts per person using your contacts.
- **Ahead and Patterns**: Learns recurring recharges, bills, rent transfers, deliveries and weekly calls from history already on the phone (SMS and call log) and live notifications. Every prediction shows whether it is **Stated**, **Learned**, or a **Guess**, and lets you choose **Show**, **Track quietly**, or **Drop**.
- **What MemoryOS sees**: One screen showing every source switch alongside what is read and what is never read, plus a 1-hour pause control, 30-day set-aside retention, time-range deletion, and local export of redacted unparsed sender samples.

## Install

1. **Download the APK** from the [latest GitHub release](https://github.com/tanzir71/memoryOS/releases/latest).
2. **Allow the install and restricted settings**:
   - Android asks you to allow installing apps from your browser or file manager.
   - On Android 13 and newer, sideloaded apps start with restricted settings locked for Notification access and SMS. Open **Settings -> Apps -> MemoryOS -> menu (top right) -> Allow restricted settings**, then return to MemoryOS to turn on the sources you want.
3. **Choose what it reads**: Start with stored SMS and call history if you want bills, recharges and call rhythms on the first day, or skip and learn from now on.

## Privacy

- **Reads**: SMS and call history you choose to import, notifications from the apps you choose, calendar events, contacts (to match names), and voice notes you record yourself.
- **Never**: Uploads anything (there is no server), records or listens to calls, opens chat apps or reads inside them, or keeps one-time codes.

## Building from source

Prerequisites: Flutter SDK matching `pubspec.yaml`, OpenJDK 21, and Android SDK.

```sh
flutter pub get
flutter analyze --no-fatal-infos
flutter test
flutter build apk --release
```

To run the app with seeded demo data without a phone's live notifications:

```sh
flutter run --dart-define=DEMO=true
```
