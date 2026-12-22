import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

class MinamiVoiceTranslateScreen extends StatefulWidget {
  const MinamiVoiceTranslateScreen({super.key});
  @override
  State<MinamiVoiceTranslateScreen> createState() => _MinamiVoiceTranslateScreenState();
}

class _MinamiVoiceTranslateScreenState extends State<MinamiVoiceTranslateScreen> {
  final stt.SpeechToText _speech = stt.SpeechToText();
  final FlutterTts _tts = FlutterTts();
  final TextEditingController _recognizedController = TextEditingController();
  static const _brand = Color(0xFF963D43);
  static const _languages = <String, String>{'ja_JP': '🇯🇵 Tiếng Nhật', 'zh_CN': '🇨🇳 Tiếng Trung', 'vi_VN': '🇻🇳 Tiếng Việt'};
  String _sourceLocale = 'ja_JP';
  String _targetLocale = 'vi_VN';
  String get _sourceCode => _sourceLocale.substring(0, 2);
  String get _targetCode => _targetLocale.substring(0, 2);
  String _translation = '';
  String _status = 'Đang chuẩn bị micro...';
  String? _error;
  bool _available = false, _listening = false, _translating = false;
  bool _autoSpeak = true;
  String _lastTranslatedText = '';

  @override
  void initState() { super.initState(); _initializeSpeech(); }

  Future<void> _initializeSpeech() async {
    try {
      final available = await _speech.initialize(
        onStatus: (status) {
          if (!mounted) return;
          setState(() {
            _listening = _speech.isListening;
            if (status == 'listening') _status = 'Đang nghe... Hãy nói rõ ràng.';
            else if (status == 'notListening' && !_translating) _status = 'Micro đã tạm dừng. Nhấn micro để nói tiếp.';
          });
        },
        onError: (error) {
          if (!mounted) return;
          setState(() { _error = error.errorMsg; _listening = false; _status = 'Không thể nhận diện giọng nói.'; });
        },
        debugLogging: false,
      );
      if (!mounted) return;
      setState(() {
        _available = available;
        _status = available ? 'Chọn ngôn ngữ rồi nhấn micro để bắt đầu.' : 'Trình duyệt chưa hỗ trợ nhận diện giọng nói.';
      });
    } catch (error) {
      if (!mounted) return;
      setState(() { _error = error.toString(); _status = 'Không khởi tạo được micro.'; });
    }
  }

  Future<void> _startListening() async {
    if (!_available) { await _initializeSpeech(); if (!_available) return; }
    setState(() { _error = null; _status = 'Đang yêu cầu quyền sử dụng micro...'; });
    try {
      await _speech.listen(
        onResult: (result) {
          if (!mounted) return;
          final text = result.recognizedWords.trim();
          setState(() {
            _recognizedController.text = text;
            _recognizedController.selection = TextSelection.collapsed(offset: text.length);
          });
          if (result.finalResult && text.isNotEmpty && text != _lastTranslatedText) {
            _lastTranslatedText = text;
            _translate(text);
          }
        },
        localeId: _sourceLocale,
        listenFor: const Duration(minutes: 1),
        pauseFor: const Duration(seconds: 4),
        partialResults: true,
        cancelOnError: false,
        listenMode: stt.ListenMode.dictation,
      );
      if (mounted) setState(() => _listening = _speech.isListening);
    } catch (error) {
      if (!mounted) return;
      setState(() { _error = error.toString(); _status = 'Không bật được micro. Hãy kiểm tra quyền micro.'; });
    }
  }

  Future<void> _stopListening() async {
    await _speech.stop();
    if (mounted) setState(() { _listening = false; _status = 'Đã dừng nghe.'; });
  }

  Future<void> _translate(String sourceText) async {
    setState(() { _translating = true; _error = null; _status = 'Đang dịch sang ngôn ngữ đích...'; });
    try {
      final sourceLanguage = _sourceCode == 'zh' ? 'zh-CN' : _sourceCode;
      final targetLanguage = _targetCode == 'zh' ? 'zh-CN' : _targetCode;
      final uri = Uri.https('translate.googleapis.com', '/translate_a/single', <String, String>{
        'client': 'gtx', 'sl': sourceLanguage, 'tl': targetLanguage, 'dt': 't', 'q': sourceText,
      });
      final result = await http.get(uri).timeout(const Duration(seconds: 20));
      if (result.statusCode != 200) throw Exception('Dịch vụ dịch trả về mã ' + result.statusCode.toString() + '.');
      final decoded = jsonDecode(utf8.decode(result.bodyBytes));
      final segments = decoded[0] as List<dynamic>;
      final translated = segments.whereType<List<dynamic>>()
          .map((segment) => segment.isNotEmpty ? segment[0]?.toString() ?? '' : '')
          .join().trim();
      if (translated.isEmpty) throw Exception('Chưa nhận được bản dịch. Hãy thử nói lại.');
      if (!mounted) return;
      setState(() { _translation = translated; _status = _listening ? 'Đã dịch. Bạn có thể tiếp tục nói.' : 'Dịch hoàn tất.'; });
      if (_autoSpeak) await _speakTranslation();
    } catch (error) {
      if (!mounted) return;
      setState(() { _error = error.toString().replaceFirst('Exception: ', ''); _status = 'Chưa dịch được. Kiểm tra kết nối rồi thử lại.'; });
    } finally {
      if (mounted) setState(() => _translating = false);
    }
  }

  Future<void> _speakTranslation() async {
    if (_translation.isEmpty) return;
    try {
      await _tts.setLanguage(_targetLocale.replaceAll('_', '-'));
      await _tts.setSpeechRate(0.46);
      await _tts.speak(_translation);
    } catch (error) {
      if (mounted) setState(() => _error = 'Không phát được giọng đọc: $error');
    }
  }

  void _swapLanguages() {
    if (_listening) _stopListening();
    setState(() {
      final previousSource = _sourceLocale;
      _sourceLocale = _targetLocale;
      _targetLocale = previousSource;
      _translation = '';
      _lastTranslatedText = '';
      _error = null;
      _status = 'Đã đổi chiều phiên dịch. Nhấn micro để nói.';
    });
  }

  void _clear() {
    _recognizedController.clear();
    setState(() { _translation = ''; _lastTranslatedText = ''; _error = null; _status = 'Đã xóa nội dung. Nhấn micro để nói tiếp.'; });
  }

  @override
  void dispose() { _speech.cancel(); _tts.stop(); _recognizedController.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFAF8F6),
      appBar: AppBar(title: const Text('MINAMI Phiên dịch trực tiếp'), backgroundColor: _brand, foregroundColor: Colors.white),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            elevation: 0, color: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: const BorderSide(color: Color(0xFFECE4E1))),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Chiều phiên dịch', style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Row(children: [
                  Expanded(child: DropdownButtonFormField<String>(
                    value: _sourceLocale, isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Người nói', border: OutlineInputBorder()),
                    items: _languages.entries.map((entry) => DropdownMenuItem(value: entry.key, child: Text(entry.value, overflow: TextOverflow.ellipsis))).toList(),
                    onChanged: _listening ? null : (value) {
                      if (value != null && value != _targetLocale) setState(() { _sourceLocale = value; _lastTranslatedText = ''; _translation = ''; });
                    },
                  )),
                  IconButton(tooltip: 'Đổi chiều phiên dịch', onPressed: _listening ? null : _swapLanguages, icon: const Icon(Icons.swap_horiz_rounded, color: _brand, size: 30)),
                  Expanded(child: DropdownButtonFormField<String>(
                    value: _targetLocale, isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Dịch sang', border: OutlineInputBorder()),
                    items: _languages.entries.map((entry) => DropdownMenuItem(value: entry.key, child: Text(entry.value, overflow: TextOverflow.ellipsis))).toList(),
                    onChanged: _listening ? null : (value) {
                      if (value != null && value != _sourceLocale) setState(() { _targetLocale = value; _lastTranslatedText = ''; _translation = ''; });
                    },
                  )),
                ]),
                const SizedBox(height: 8),
                const Text('Có thể dịch Nhật ⇄ Việt, Trung ⇄ Việt và Nhật ⇄ Trung.', style: TextStyle(fontSize: 12, color: Colors.black54)),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Tự động đọc bản dịch', style: TextStyle(fontSize: 14)),
                  value: _autoSpeak,
                  activeColor: _brand,
                  onChanged: (value) => setState(() => _autoSpeak = value),
                ),
                const SizedBox(height: 8),
                Center(child: Column(children: [
                  GestureDetector(
                    onTap: _available ? (_listening ? _stopListening : _startListening) : _initializeSpeech,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180), width: 92, height: 92,
                      decoration: BoxDecoration(color: _listening ? Colors.red.shade50 : const Color(0xFFFFF1EF), shape: BoxShape.circle, border: Border.all(color: _listening ? Colors.red : _brand, width: 2)),
                      child: Icon(_listening ? Icons.stop_rounded : Icons.mic_rounded, size: 42, color: _listening ? Colors.red : _brand),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(_listening ? 'Nhấn để dừng' : 'Nhấn để nói', style: const TextStyle(color: _brand, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Text(_status, textAlign: TextAlign.center, style: const TextStyle(color: Colors.black54)),
                ])),
                if (!_available) const Padding(
                  padding: EdgeInsets.only(top: 10),
                  child: Text('Hãy mở MINAMI bằng Chrome hoặc trình duyệt hỗ trợ Web Speech API, dùng HTTPS và cho phép truy cập micro.', style: TextStyle(fontSize: 12, color: Colors.black54)),
                ),
              ]),
            ),
          ),
          const SizedBox(height: 14),
          _sectionTitle('VĂN BẢN NHẬN DIỆN'),
          const SizedBox(height: 8),
          TextField(
            controller: _recognizedController, minLines: 3, maxLines: 7,
            decoration: InputDecoration(hintText: 'Lời nói của bạn sẽ xuất hiện ở đây...', filled: true, fillColor: Colors.white, border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none)),
          ),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(child: _sectionTitle('BẢN DỊCH ' + _languages[_targetLocale]!.toUpperCase())),
            if (_translating) const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
            IconButton(tooltip: 'Nghe bản dịch', onPressed: _translation.isEmpty ? null : _speakTranslation, icon: const Icon(Icons.volume_up_rounded, color: _brand)),
            IconButton(tooltip: 'Xóa nội dung', onPressed: _clear, icon: const Icon(Icons.delete_outline)),
          ]),
          Container(
            width: double.infinity, constraints: const BoxConstraints(minHeight: 112), padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0xFFECE4E1))),
            child: SelectableText(_translation.isEmpty ? 'Bản dịch sẽ hiển thị tại đây sau khi bạn nói xong một câu.' : _translation,
              style: TextStyle(fontSize: 17, height: 1.5, color: _translation.isEmpty ? Colors.black45 : Colors.black87)),
          ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(_error!, style: const TextStyle(color: Colors.red, fontSize: 13)),
          ],
          const SizedBox(height: 14),
          const Text('Lưu ý: Nhận diện giọng nói phụ thuộc vào trình duyệt và ngôn ngữ đã chọn. Văn bản nhận diện được gửi tới dịch vụ dịch trực tuyến để chuyển sang ngôn ngữ đích đã chọn; không nói thông tin nhạy cảm.', style: TextStyle(fontSize: 12, color: Colors.black54, height: 1.4)),
        ],
      ),
    );
  }

  Widget _sectionTitle(String value) => Text(value, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: _brand, letterSpacing: 0.4));
}
