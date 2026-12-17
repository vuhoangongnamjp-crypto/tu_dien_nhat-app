import 'package:material_ui/material_ui.dart';
import '../models/dokkai_clean_item.dart';
import '../services/dokkai_loader.dart';

class DokkaiScreen extends StatefulWidget {
  const DokkaiScreen({super.key});

  @override
  State<DokkaiScreen> createState() => _DokkaiScreenState();
}

class _DokkaiScreenState extends State<DokkaiScreen> {
  final DokkaiLoader _loader = DokkaiLoader();
  late Future<List<DokkaiCleanItem>> _futureItems;
  int _selectedIndex = 0;
  bool _showTranslation = false;
  final Map<int, int> _selectedAnswers = {};

  @override
  void initState() {
    super.initState();
    _futureItems = _loader.loadItems(syncFromGithub: false);
  }

  void _refresh({bool syncFromGithub = true}) {
    setState(() {
      _selectedAnswers.clear();
      _futureItems = _loader.loadItems(syncFromGithub: syncFromGithub);
    });
  }

  void _selectLesson(int newIndex) {
    setState(() {
      _selectedIndex = newIndex;
      _showTranslation = false;
      _selectedAnswers.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Đọc hiểu N3 (Dokkai)'),
        actions: [
          IconButton(
            tooltip: 'Bật/tắt bản dịch tiếng Việt',
            icon: Icon(
              _showTranslation ? Icons.translate : Icons.translate_outlined,
            ),
            onPressed: () =>
                setState(() => _showTranslation = !_showTranslation),
          ),
          IconButton(
            tooltip: 'Đồng bộ dữ liệu từ GitHub',
            icon: const Icon(Icons.sync),
            onPressed: () => _refresh(syncFromGithub: true),
          ),
        ],
      ),
      body: FutureBuilder<List<DokkaiCleanItem>>(
        future: _futureItems,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('Lỗi tải dữ liệu: ${snapshot.error}'),
                    const SizedBox(height: 12),
                    ElevatedButton(
                      onPressed: () => _refresh(syncFromGithub: false),
                      child: const Text('Thử đọc dữ liệu offline'),
                    ),
                  ],
                ),
              ),
            );
          }

          final items = snapshot.data ?? [];
          if (items.isEmpty) {
            return const Center(child: Text('Chưa có bài đọc hiểu nào.'));
          }

          final safeIndex = _selectedIndex.clamp(0, items.length - 1);
          final current = items[safeIndex];

          return Column(
            children: [
              SizedBox(
                height: 52,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  itemCount: items.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (context, idx) {
                    final item = items[idx];
                    final isSelected = idx == safeIndex;
                    return ChoiceChip(
                      label: Text('${item.id}. ${item.title}'),
                      selected: isSelected,
                      onSelected: (_) => _selectLesson(idx),
                    );
                  },
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Text(
                      'Bài ${current.id} — ${current.title}',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 12),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: SelectableText(
                          current.passageJp,
                          style: const TextStyle(fontSize: 16, height: 1.7),
                        ),
                      ),
                    ),
                    if (_showTranslation &&
                        current.translationVi.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Card(
                        color: Theme.of(context)
                            .colorScheme
                            .surfaceContainerHighest,
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Bản dịch tiếng Việt',
                                style: TextStyle(fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 6),
                              SelectableText(
                                current.translationVi,
                                style:
                                    const TextStyle(fontSize: 15, height: 1.6),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    ...List.generate(current.questions.length, (qIdx) {
                      final q = current.questions[qIdx];
                      final picked = _selectedAnswers[qIdx];
                      return Card(
                        margin: const EdgeInsets.only(bottom: 12),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: RadioGroup<int>(
                            groupValue: picked,
                            onChanged: (val) {
                              if (val != null) {
                                setState(() => _selectedAnswers[qIdx] = val);
                              }
                            },
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  q.question,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 15,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                ...q.options.map((opt) {
                                  final isPicked = picked == opt.index;
                                  return ListTile(
                                    dense: true,
                                    contentPadding: EdgeInsets.zero,
                                    leading: Radio<int>(value: opt.index),
                                    title: Text('${opt.index}. ${opt.text}'),
                                    tileColor: isPicked
                                        ? Theme.of(context)
                                            .colorScheme
                                            .primaryContainer
                                            .withValues(alpha: 0.35)
                                        : null,
                                    onTap: () => setState(
                                      () => _selectedAnswers[qIdx] = opt.index,
                                    ),
                                  );
                                }),
                              ],
                            ),
                          ),
                        ),
                      );
                    }),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
