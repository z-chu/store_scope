# ui_state example

Loads a list from a fake API that answers after a second and fails every third
call. Tap refresh to see a refresh keep the old list on screen (with a thin
progress bar), and a failure with old data keep showing it.

Listening uses `.build` from
[listenable_kit](https://pub.dev/packages/listenable_kit); Flutter's
`ValueListenableBuilder` works just as well.

```bash
flutter run
```
