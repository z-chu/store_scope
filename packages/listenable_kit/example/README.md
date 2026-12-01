# listenable_kit example

A bottom navigation bar with two tabs. The "Price" tab shows a ticking price
through a `ComputedNotifier`, and how many times it was computed.

Switch to the other tab, or open a page on top, then come back: the price kept
ticking, but the label was not computed while it was hidden.

```bash
flutter run
```
