import 'package:material_ui/material_ui.dart';

import '../../app/app.dart';
import '../../content/item.dart';
import 'practice_screen.dart';

class PracticeListScreen extends StatelessWidget {
  const PracticeListScreen({super.key, required this.services});
  final AppServices services;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Personal Teacher: Practice')),
      body: FutureBuilder<List<Item>>(
        future: services.content.allItems(),
        builder: (context, snap) {
          if (snap.hasError) {
            return Center(child: Text('Could not load items: ${snap.error}'));
          }
          final items = snap.data;
          if (items == null) {
            return const Center(child: CircularProgressIndicator());
          }
          return ListView.separated(
            itemCount: items.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (context, i) => ListTile(
              key: ValueKey('practice-${items[i].id}'),
              title: Text(items[i].spec.displayName),
              subtitle: Text('Topic: ${items[i].topic}'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => PracticeScreen(item: items[i]),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
