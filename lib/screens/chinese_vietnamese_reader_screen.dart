import 'package:material_ui/material_ui.dart';

import '../tts_reader.dart';

/// A bilingual reader independent from dictionary assets. Users can paste
/// any Mandarin text and its Vietnamese translation.
class ChineseVietnameseReaderScreen extends StatefulWidget {
  const ChineseVietnameseReaderScreen({super.key});

  @override
  State<ChineseVietnameseReaderScreen> createState() =>
      _ChineseVietnameseReaderScreenState();
}

class _ChineseVietnameseReaderScreenState
    extends State<ChineseVietnameseReaderScreen> {
  static const _brand = Color(0xFF1E5A78);
  final _chineseController = TextEditingController(
    text: '你好。欢迎来到 MINAMI。',
  );
  final _vietnameseController = TextEditingController(
    text: 'Xin chào. Chào mừng bạn đến với MINAMI.',
  );

  @override
  void dispose() {
    _chineseController.dispose();
    _vietnameseController.dispose();
    TtsReader.stop();
    super.dispose();
  }

  String get _chinese => _chineseController.text.trim();
  String get _vietnamese => _vietnameseController.text.trim();

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F8FA),
      appBar: AppBar(
        title: const Text(
          'Trình đọc song ngữ Trung – Việt',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: _brand,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            tooltip: 'Dừng đọc',
            onPressed: TtsReader.stop,
            icon: const Icon(Icons.stop_circle_outlined),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              elevation: 0,
              color: Colors.white,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.headphones_rounded, color: _brand),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Nghe lần lượt tiếng Trung rồi tiếng Việt',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Dán văn bản tiếng Trung và bản dịch tương ứng. MINAMI sẽ dùng giọng phổ thông Trung Quốc (zh-CN), sau đó chuyển sang tiếng Việt (vi-VN).',
                      style: TextStyle(
                        color: Colors.blueGrey.shade700,
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            _buildTextCard(
              title: 'Tiếng Trung (普通话)',
              subtitle: 'Văn bản gốc – giọng đọc zh-CN',
              controller: _chineseController,
              hint: 'Nhập hoặc dán nội dung tiếng Trung...',
              icon: Icons.translate_rounded,
            ),
            const SizedBox(height: 12),
            _buildTextCard(
              title: 'Tiếng Việt',
              subtitle: 'Bản dịch – giọng đọc vi-VN',
              controller: _vietnameseController,
              hint: 'Nhập hoặc dán bản dịch tiếng Việt...',
              icon: Icons.subtitles_rounded,
            ),
            const SizedBox(height: 16),
            ValueListenableBuilder<TtsPlaybackState>(
              valueListenable: TtsReader.state,
              builder: (context, playback, _) {
                final isBilingual = playback.isSpeaking &&
                    playback.activeKey == 'zh_vi_reader_bilingual';
                final isChinese = playback.isSpeaking &&
                    playback.activeKey == 'zh_vi_reader_chinese';
                final isVietnamese = playback.isSpeaking &&
                    playback.activeKey == 'zh_vi_reader_vietnamese';

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: _brand,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 15),
                      ),
                      onPressed: isBilingual
                          ? TtsReader.stop
                          : () {
                              if (_chinese.isEmpty && _vietnamese.isEmpty) {
                                _showMessage('Hãy nhập nội dung trước khi đọc.');
                                return;
                              }
                              TtsReader.speakChineseVietnamese(
                                chineseText: _chinese,
                                vietnameseText: _vietnamese,
                                keyId: 'zh_vi_reader_bilingual',
                              );
                            },
                      icon: Icon(
                        isBilingual
                            ? Icons.stop
                            : Icons.record_voice_over_rounded,
                      ),
                      label: Text(
                        isBilingual
                            ? 'Dừng đọc song ngữ'
                            : 'Đọc song ngữ Trung → Việt',
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        OutlinedButton.icon(
                          onPressed: isChinese
                              ? TtsReader.stop
                              : () {
                                  if (_chinese.isEmpty) {
                                    _showMessage('Hãy nhập văn bản tiếng Trung.');
                                    return;
                                  }
                                  TtsReader.speakChinese(
                                    _chinese,
                                    keyId: 'zh_vi_reader_chinese',
                                  );
                                },
                          icon: Icon(
                            isChinese ? Icons.stop : Icons.volume_up_rounded,
                          ),
                          label: const Text('Chỉ đọc tiếng Trung'),
                        ),
                        OutlinedButton.icon(
                          onPressed: isVietnamese
                              ? TtsReader.stop
                              : () {
                                  if (_vietnamese.isEmpty) {
                                    _showMessage('Hãy nhập bản dịch tiếng Việt.');
                                    return;
                                  }
                                  TtsReader.speakVietnamese(
                                    _vietnamese,
                                    keyId: 'zh_vi_reader_vietnamese',
                                  );
                                },
                          icon: Icon(
                            isVietnamese ? Icons.stop : Icons.volume_up_rounded,
                          ),
                          label: const Text('Chỉ đọc tiếng Việt'),
                        ),
                      ],
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () {
                  _chineseController.clear();
                  _vietnameseController.clear();
                  setState(() {});
                  TtsReader.stop();
                },
                icon: const Icon(Icons.delete_outline),
                label: const Text('Xóa nội dung'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTextCard({
    required String title,
    required String subtitle,
    required TextEditingController controller,
    required String hint,
    required IconData icon,
  }) {
    return Card(
      elevation: 0,
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: _brand),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      Text(
                        subtitle,
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.blueGrey.shade600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              controller: controller,
              minLines: 5,
              maxLines: 12,
              textInputAction: TextInputAction.newline,
              decoration: InputDecoration(
                hintText: hint,
                filled: true,
                fillColor: const Color(0xFFF8FAFC),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onChanged: (_) => setState(() {}),
            ),
          ],
        ),
      ),
    );
  }
}
