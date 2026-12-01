import 'dart:async';

import 'package:flutter/material.dart';
import 'package:listenable_kit/listenable_kit.dart';

/// A price that ticks every 300 ms, plus a derived label that counts how many
/// times it was computed.
///
/// Switch tabs or open the detail page and watch the counter: while the
/// "Price" tab is hidden, nothing listens to [label], so it isn't computed —
/// even though [price] keeps ticking.
class PriceModel {
  PriceModel() {
    _timer = Timer.periodic(const Duration(milliseconds: 300), (_) {
      price.value += 1;
    });
  }

  late final Timer _timer;

  final price = ValueNotifier<int>(100);
  final computeCount = ValueNotifier<int>(0);

  late final label = price.computed((value) {
    // Counting from inside compute is only for the demo.
    scheduleMicrotask(() => computeCount.value++);
    return '\$${(value / 100).toStringAsFixed(2)}';
  });

  void dispose() {
    _timer.cancel();
    label.dispose();
    price.dispose();
    computeCount.dispose();
  }
}

void main() => runApp(const App());

class App extends StatelessWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context) => const MaterialApp(home: Shell());
}

class Shell extends StatefulWidget {
  const Shell({super.key});

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  final tab = ValueNotifier<int>(0);
  final model = PriceModel();

  @override
  void dispose() {
    tab.dispose();
    model.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return tab.build(
      (index) => Scaffold(
        body: IndexedStack(
          index: index,
          children: [
            VisibilityScope.indexed(
              index: 0,
              currentIndex: tab,
              child: PricePage(model: model),
            ),
            VisibilityScope.indexed(
              index: 1,
              currentIndex: tab,
              child: const Center(child: Text('Nothing to see here')),
            ),
          ],
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: index,
          onDestinationSelected: (i) => tab.value = i,
          destinations: const [
            NavigationDestination(icon: Icon(Icons.show_chart), label: 'Price'),
            NavigationDestination(
              icon: Icon(Icons.info_outline),
              label: 'Other',
            ),
          ],
        ),
      ),
    );
  }
}

class PricePage extends StatelessWidget {
  const PricePage({super.key, required this.model});

  final PriceModel model;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Gated by the nearest VisibilityScope: stops listening while the
          // tab is hidden or covered, rebuilds once when it is back.
          model.label.build(
            (label) => Text(label, style: const TextStyle(fontSize: 48)),
          ),
          const SizedBox(height: 8),
          model.computeCount.build(
            (count) => Text('label computed $count times'),
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed:
                () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder:
                        (_) => Scaffold(
                          appBar: AppBar(title: const Text('Detail')),
                          body: const Center(
                            child: Text('The price page is covered now.'),
                          ),
                        ),
                  ),
                ),
            child: const Text('Open a page on top'),
          ),
        ],
      ),
    );
  }
}
