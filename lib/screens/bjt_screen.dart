import 'dart:convert';
import 'package:flutter/services.dart' show rootBundle;
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

class BjtPracticeItem {
  final int id;
  final String section;
  final String levelBand;
  final String title;
  final String sourceName;
  final String sourceUrl;
  final String licenseNote;
  final String verificationStatus;
  final String passageJp;
  final String translationVi;
  final List<Map<String, dynamic>> questions;
  final List<int> answerKey;
  final String notesVi;

  const BjtPracticeItem({
    required this.id,
    required this.section,
    required this.levelBand,
    required this.title,
    required this.sourceName,
    required this.sourceUrl,
    required this.licenseNote,
    required this.verificationStatus,
    required this.passageJp,
    required this.translationVi,
    required this.questions,
    required this.answerKey,
    required this.notesVi,
  });

  bool get isReferenceOnly => verificationStatus == 'reference_linked';

  factory BjtPracticeItem.fromJson(Map<String, dynamic> json) {
    final rawQuestions = json['questions'];
    final questions = <Map<String, dynamic>>[];
    if (rawQuestions is List) {
      for (final q in rawQuestions) {
        if (q is Map) questions.add(Map<String, dynamic>.from(q));
      }
    }
    final rawAnswers = json['answer_key'];
    final answers = <int>[];
    if (rawAnswers is List) {
      for (final a in rawAnswers) {
        final parsed = a is int ? a : int.tryParse(a?.toString() ?? '');
        if (parsed != null) answers.add(parsed);
      }
    }
    return BjtPracticeItem(
      id: (json['id'] is int)
          ? json['id'] as int
          : int.tryParse(json['id']?.toString() ?? '') ?? 0,
      section: json['section']?.toString() ?? '',
      levelBand: json['level_band']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      sourceName: json['source_name']?.toString() ?? '',
      sourceUrl: json['source_url']?.toString() ?? '',
      licenseNote: json['license_note']?.toString() ?? '',
      verificationStatus:
          json['verification_status']?.toString() ?? 'unverified_draft',
      passageJp: json['passage_jp']?.toString() ?? '',
      translationVi: json['translation_vi']?.toString() ?? '',
      questions: questions,
      answerKey: answers,
      notesVi: json['notes_vi']?.toString() ?? '',
    );
  }
}

class BjtScreen extends StatefulWidget {
  const BjtScreen({super.key});

  @override
  State<BjtScreen> createState() => _BjtScreenState();
}

class _BjtScreenState extends State<BjtScreen> {
  static const _brand = Color(0xFF963D43);
  late Future<List<BjtPracticeItem>> _futureItems;
  int _selectedIndex = 0;
  bool _showTranslation = false;
  final Map<int, int> _picked = {};
  bool _checked = false;

  @override
  void initState() {
    super.initState();
    _futureItems = _loadItems();
  }

  Future<List<BjtPracticeItem>> _loadItems() async {
    final raw = await rootBundle.loadString('assets/bjt_practice.json');
    final decoded = jsonDecode(raw);
    if (decoded is! List) return const [];
    return decoded
        .whereType<Map>()
        .map((e) => BjtPracticeItem.fromJson(Map<String, dynamic>.from(e)))
        .where((item) => item.id > 0)
        .toList();
  }

  Future<void> _openSource(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Không mở được liên kết nguồn.')),
      );
    }
  }

  Widget _buildStatusBadge(BjtPracticeItem item) {
    final isRef = item.isReferenceOnly;
    final bg = isRef ? const Color(0xFFE8F3FC) : const Color(0xFFFFF4E5);
    final fg = isRef ? const Color(0xFF155A8A) : const Color(0xFF9A3412);
    final icon = isRef ? Icons.link_rounded : Icons.fact_check_outlined;
    final label = isRef
        ? 'Tham khảo nguồn chính thức'
        : 'Chưa đối chiếu (Bản nháp luyện tập)';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: fg.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: fg),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: fg,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFAF8F6),
      appBar: AppBar(
        title: const Text(
          'Luyện thi BJT',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: _brand,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            tooltip: 'Bật/tắt bản dịch tiếng Việt',
            icon: Icon(
              _showTranslation ? Icons.translate : Icons.translate_outlined,
            ),
            onPressed: () =>
                setState(() => _showTranslation = !_showTranslation),
          ),
        ],
      ),
      body: FutureBuilder<List<BjtPracticeItem>>(
        future: _futureItems,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Text('Không tải được dữ liệu BJT: ${snapshot.error}'),
              ),
            );
          }
          final items = snapshot.data ?? const [];
          if (items.isEmpty) {
            return const Center(child: Text('Chưa có bài luyện tập BJT.'));
          }
          final safeIdx = _selectedIndex.clamp(0, items.length - 1);
          final item = items[safeIdx];

          return Column(
            children: [
              SizedBox(
                height: 50,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  itemCount: items.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (context, idx) {
                    final current = items[idx];
                    return ChoiceChip(
                      label: Text('${current.id}. ${current.title}'),
                      selected: idx == safeIdx,
                      onSelected: (_) {
                        setState(() {
                          _selectedIndex = idx;
                          _showTranslation = false;
                          _picked.clear();
                          _checked = false;
                        });
                      },
                    );
                  },
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        _buildStatusBadge(item),
                        if (item.levelBand.isNotEmpty)
                          Chip(
                            label: Text('Mức tham chiếu: ${item.levelBand}'),
                            visualDensity: VisualDensity.compact,
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      item.title,
                      style: Theme.of(context)
                          .textTheme
                          .titleLarge
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    if (item.section.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          item.section,
                          style: const TextStyle(
                            fontSize: 13,
                            color: _brand,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    const SizedBox(height: 12),
                    Card(
                      elevation: 0,
                      color: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: const BorderSide(color: Color(0xFFE7DED9)),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: SelectableText(
                          item.passageJp,
                          style: const TextStyle(fontSize: 15.5, height: 1.7),
                        ),
                      ),
                    ),
                    if (_showTranslation && item.translationVi.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Card(
                        elevation: 0,
                        color: const Color(0xFFF6EFEA),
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
                                item.translationVi,
                                style: const TextStyle(fontSize: 14.5, height: 1.6),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    ...List.generate(item.questions.length, (qIdx) {
                      final q = item.questions[qIdx];
                      final options = (q['options'] as List? ?? const [])
                          .whereType<Map>()
                          .toList();
                      final expected = qIdx < item.answerKey.length
                          ? item.answerKey[qIdx]
                          : null;
                      final explanation = q['explanation_vi']?.toString() ?? '';
                      return Card(
                        elevation: 0,
                        color: Colors.white,
                        margin: const EdgeInsets.only(bottom: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                          side: const BorderSide(color: Color(0xFFE7DED9)),
                        ),
                        child: RadioGroup<int>(
                          groupValue: _picked[qIdx],
                          onChanged: (v) {
                            if (!_checked && v != null) {
                              setState(() => _picked[qIdx] = v);
                            }
                          },
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  q['question']?.toString() ?? '',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 15,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                ...options.map((opt) {
                                  final optIdx = (opt['index'] is int)
                                      ? opt['index'] as int
                                      : int.tryParse(
                                              opt['index']?.toString() ?? '') ??
                                          0;
                                  final isPicked = _picked[qIdx] == optIdx;
                                  final isAnswer = _checked && expected == optIdx;
                                  final isWrong =
                                      _checked && isPicked && expected != optIdx;
                                  return ListTile(
                                    dense: true,
                                    contentPadding: EdgeInsets.zero,
                                    leading: Radio<int>(value: optIdx),
                                    title: Text(
                                        '$optIdx. ${opt['text']?.toString() ?? ''}'),
                                    tileColor: isAnswer
                                        ? Colors.green.withValues(alpha: 0.12)
                                        : isWrong
                                            ? Colors.red.withValues(alpha: 0.12)
                                            : null,
                                    onTap: _checked
                                        ? null
                                        : () => setState(
                                              () => _picked[qIdx] = optIdx,
                                            ),
                                  );
                                }),
                                if (_checked && explanation.isNotEmpty) ...[
                                  const SizedBox(height: 6),
                                  Text(
                                    'Gợi ý giải thích (chưa đối chiếu độc lập): $explanation',
                                    style: const TextStyle(
                                      fontSize: 13,
                                      color: Colors.black87,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      );
                    }),
                    if (item.questions.isNotEmpty)
                      Row(
                        children: [
                          Expanded(
                            child: FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: _brand,
                                foregroundColor: Colors.white,
                              ),
                              onPressed: _checked ||
                                      _picked.length != item.questions.length
                                  ? null
                                  : () => setState(() => _checked = true),
                              icon: const Icon(Icons.visibility_outlined),
                              label: const Text('Xem đáp án tham khảo'),
                            ),
                          ),
                          if (_checked) ...[
                            const SizedBox(width: 8),
                            IconButton(
                              tooltip: 'Làm lại',
                              onPressed: () => setState(() {
                                _picked.clear();
                                _checked = false;
                              }),
                              icon: const Icon(Icons.refresh),
                            ),
                          ],
                        ],
                      ),
                    const SizedBox(height: 16),
                    Card(
                      elevation: 0,
                      color: const Color(0xFFF3F6F9),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: const BorderSide(color: Color(0xFFD0DCE7)),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Nguồn trích dẫn & ghi chú bản quyền',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 13.5,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              item.sourceName,
                              style: const TextStyle(fontSize: 13),
                            ),
                            if (item.licenseNote.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                item.licenseNote,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: Colors.black54,
                                ),
                              ),
                            ],
                            if (item.notesVi.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                item.notesVi,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: Color(0xFF9A3412),
                                ),
                              ),
                            ],
                            if (item.sourceUrl.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              OutlinedButton.icon(
                                onPressed: () => _openSource(item.sourceUrl),
                                icon: const Icon(Icons.open_in_new, size: 16),
                                label: const Text('Mở trang nguồn chính thức'),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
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
