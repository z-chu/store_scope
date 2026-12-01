import 'package:flutter/material.dart';
import 'package:listenable_kit/listenable_kit.dart';
import 'package:ui_state/ui_state.dart';

/// Pretends to be a server: answers after a second, and fails every third
/// call.
class FakeApi {
  int _calls = 0;

  Future<List<String>> fetchFruits() async {
    await Future<void>.delayed(const Duration(seconds: 1));
    _calls++;
    if (_calls % 3 == 0) throw Exception('Network error (call $_calls)');
    return ['Apple', 'Banana', 'Cherry', 'Durian'].sublist(0, 1 + _calls % 4);
  }
}

void main() => runApp(const MaterialApp(home: FruitPage()));

class FruitPage extends StatefulWidget {
  const FruitPage({super.key});

  @override
  State<FruitPage> createState() => _FruitPageState();
}

class _FruitPageState extends State<FruitPage> {
  final api = FakeApi();
  final fruits = UiStateNotifier<List<String>>();

  @override
  void initState() {
    super.initState();
    load();
  }

  void load() => fruits.run(api.fetchFruits);

  @override
  void dispose() {
    fruits.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Fruits'),
        actions: [IconButton(icon: const Icon(Icons.refresh), onPressed: load)],
        // A thin progress bar while refreshing over existing data.
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(4),
          child: fruits.build(
            (state) =>
                state.isRefreshing
                    ? const LinearProgressIndicator()
                    : const SizedBox(height: 4),
          ),
        ),
      ),
      body: fruits.build(
        (state) => switch (state) {
          UiInitial() => const SizedBox.shrink(),
          // First load: nothing to show yet.
          UiLoading(fallback: null) => const Center(
            child: CircularProgressIndicator(),
          ),
          // Refreshing, or failed, with previous data: keep showing it.
          UiLoading(fallback: final items?) => FruitList(items),
          UiFailure(fallback: final items?) => FruitList(items),
          UiSuccess(:final value) => FruitList(value),
          UiFailure(:final error, :final retry) => Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('$error'),
                TextButton(onPressed: retry, child: const Text('Retry')),
              ],
            ),
          ),
        },
      ),
    );
  }
}

class FruitList extends StatelessWidget {
  const FruitList(this.items, {super.key});

  final List<String> items;

  @override
  Widget build(BuildContext context) => ListView(
    children: [for (final item in items) ListTile(title: Text(item))],
  );
}
