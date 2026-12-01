import 'package:flutter/material.dart';
import 'package:ui_state_kit/ui_state_kit.dart';

/// A fake server: answers after one second, and fails every third call.
class FakeApi {
  int _calls = 0;

  Future<List<String>> fetchFruits() async {
    await Future<void>.delayed(const Duration(seconds: 1));
    _calls++;
    if (_calls % 3 == 0) {
      throw Exception('Network error');
    }
    return ['Apple', 'Banana', 'Cherry'];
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

  // Holds the state of the request: initial, loading, success or failure.
  final fruits = UiStateNotifier<List<String>>();

  @override
  void initState() {
    super.initState();
    load();
  }

  void load() {
    // Sets loading, calls the function, then sets success or failure.
    fruits.run(() => api.fetchFruits());
  }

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
      ),
      body: ValueListenableBuilder<UiState<List<String>>>(
        valueListenable: fruits,
        builder: (context, state, child) {
          if (state.isLoading) {
            return const Center(child: CircularProgressIndicator());
          }
          if (state.isFailure) {
            return Center(
              child: TextButton(onPressed: load, child: const Text('Retry')),
            );
          }
          if (state.isSuccess) {
            final items = state.value!;
            return ListView(
              children: [for (final item in items) ListTile(title: Text(item))],
            );
          }
          return const SizedBox(); // initial: nothing requested yet
        },
      ),
    );
  }
}
