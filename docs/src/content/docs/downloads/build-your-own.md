---
title: Build from source
---

Install Git and the [Dart SDK](https://dart.dev/get-dart) version required by [server/pubspec.yaml](https://github.com/LinwoodDev/Swamp/blob/develop/server/pubspec.yaml).

```bash
git clone --branch develop https://github.com/LinwoodDev/Swamp.git
cd Swamp/server
dart pub get
dart compile exe bin/swamp.dart
```

Run `./bin/swamp.exe` on Linux or macOS, or `.\bin\swamp.exe` in Windows PowerShell.
See the [setup guide](/docs/v1/setup/) to configure the server.
