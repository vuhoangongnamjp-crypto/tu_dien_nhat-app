import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'social/supabase_social_service.dart';

class LifeArticleAdminScreen extends StatefulWidget {
  const LifeArticleAdminScreen({super.key});

  @override
  State<LifeArticleAdminScreen> createState() => _LifeArticleAdminScreenState();
}

class _LifeArticleAdminScreenState extends State<LifeArticleAdminScreen> {
  final _client = SupabaseSocialService.instance.client;
  List<Map<String, dynamic>> _articles = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadArticles();
  }

  Future<void> _loadArticles() async {
    final client = _client;
    if (client == null) {
      setState(() { _loading = false; _error = 'MINAMI chưa kết nối được Supabase.'; });
      return;
    }
    try {
      final rows = await client.from('life_articles').select().order('updated_at', ascending: false);
      if (!mounted) return;
      setState(() {
        _articles = List<Map<String, dynamic>>.from(rows);
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() { _loading = false; _error = 'Không tải được bài viết: $e'; });
    }
  }

  String _slugify(String value) {
    const replacements = {'á':'a','à':'a','ả':'a','ã':'a','ạ':'a','ă':'a','ắ':'a','ằ':'a','ẳ':'a','ẵ':'a','ặ':'a','â':'a','ấ':'a','ầ':'a','ẩ':'a','ẫ':'a','ậ':'a','é':'e','è':'e','ẻ':'e','ẽ':'e','ẹ':'e','ê':'e','ế':'e','ề':'e','ể':'e','ễ':'e','ệ':'e','í':'i','ì':'i','ỉ':'i','ĩ':'i','ị':'i','ó':'o','ò':'o','ỏ':'o','õ':'o','ọ':'o','ô':'o','ố':'o','ồ':'o','ổ':'o','ỗ':'o','ộ':'o','ơ':'o','ớ':'o','ờ':'o','ở':'o','ỡ':'o','ợ':'o','ú':'u','ù':'u','ủ':'u','ũ':'u','ụ':'u','ư':'u','ứ':'u','ừ':'u','ử':'u','ữ':'u','ự':'u','ý':'y','ỳ':'y','ỷ':'y','ỹ':'y','ỵ':'y','đ':'d'};
    var result = value.toLowerCase();
    replacements.forEach((a,b) => result = result.replaceAll(a,b));
    return result.replaceAll(RegExp(r'[^a-z0-9]+'), '-').replaceAll(RegExp(r'^-|-$'), '');
  }

  Future<void> _editArticle([Map<String, dynamic>? article]) async {
    final title = TextEditingController(text: article?['title'] ?? '');
    final slug = TextEditingController(text: article?['slug'] ?? '');
    final excerpt = TextEditingController(text: article?['excerpt'] ?? '');
    final body = TextEditingController(text: article?['body'] ?? '');
    final category = TextEditingController(text: article?['category'] ?? 'SIM & Internet');
    final cover = TextEditingController(text: article?['cover_image_url'] ?? '');
    var status = (article?['status'] ?? 'draft').toString();
    final formKey = GlobalKey<FormState>();
    final action = await showDialog<String>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(article == null ? 'Tạo bài viết mới' : 'Chỉnh sửa bài viết'),
          content: SizedBox(
            width: 560,
            child: SingleChildScrollView(
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFormField(controller: title, decoration: const InputDecoration(labelText: 'Tiêu đề'), validator: (v) => (v == null || v.trim().isEmpty) ? 'Nhập tiêu đề' : null),
                    TextFormField(controller: slug, decoration: const InputDecoration(labelText: 'Đường dẫn (slug)')),
                    TextFormField(controller: category, decoration: const InputDecoration(labelText: 'Chủ đề')),
                    TextFormField(controller: excerpt, decoration: const InputDecoration(labelText: 'Mô tả ngắn'), maxLines: 2),
                    TextFormField(controller: cover, decoration: const InputDecoration(labelText: 'Ảnh bìa (URL, không bắt buộc)')),
                    TextFormField(controller: body, decoration: const InputDecoration(labelText: 'Nội dung bài viết'), minLines: 8, maxLines: 16, validator: (v) => (v == null || v.trim().isEmpty) ? 'Nhập nội dung' : null),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      value: status,
                      decoration: const InputDecoration(labelText: 'Trạng thái'),
                      items: const [
                        DropdownMenuItem(value: 'draft', child: Text('Bản nháp')),
                        DropdownMenuItem(value: 'published', child: Text('Xuất bản')),
                      ],
                      onChanged: (v) { if (v != null) setDialogState(() => status = v); },
                    ),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Hủy')),
            FilledButton(
              onPressed: () {
                if (!formKey.currentState!.validate()) return;
                if (slug.text.trim().isEmpty) slug.text = _slugify(title.text);
                Navigator.pop(dialogContext, 'save');
              },
              child: const Text('Lưu bài viết'),
            ),
          ],
        ),
      ),
    );
    if (action != 'save' || !mounted) return;
    final client = _client;
    final user = client?.auth.currentUser;
    if (client == null || user == null) return;
    try {
      final now = DateTime.now().toUtc().toIso8601String();
      final data = <String, dynamic>{
        'title': title.text.trim(),
        'slug': slug.text.trim().isEmpty ? _slugify(title.text) : slug.text.trim(),
        'excerpt': excerpt.text.trim(),
        'body': body.text.trim(),
        'category': category.text.trim().isEmpty ? 'Khác' : category.text.trim(),
        'cover_image_url': cover.text.trim().isEmpty ? null : cover.text.trim(),
        'status': status,
        'author_id': user.id,
        'updated_at': now,
        'published_at': status == 'published' ? (article?['published_at'] ?? now) : null,
      };
      if (article == null) {
        await client.from('life_articles').insert(data);
      } else {
        await client.from('life_articles').update(data).eq('id', article['id']);
      }
      await _loadArticles();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Đã lưu bài viết.')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Lưu chưa thành công: $e')));
    }
  }

  Future<void> _deleteArticle(Map<String, dynamic> article) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Xóa bài viết?'),
        content: Text('Bạn có chắc muốn xóa “${article['title']}”?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Hủy')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Xóa')),
        ],
      ),
    );
    if (yes != true) return;
    try {
      await _client!.from('life_articles').delete().eq('id', article['id']);
      await _loadArticles();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Xóa chưa thành công: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Quản trị bài viết MINAMI')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _editArticle(),
        icon: const Icon(Icons.add),
        label: const Text('Bài viết mới'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Padding(padding: const EdgeInsets.all(20), child: Text(_error!)))
              : RefreshIndicator(
                  onRefresh: _loadArticles,
                  child: _articles.isEmpty
                      ? ListView(children: const [SizedBox(height: 120), Center(child: Text('Chưa có bài viết. Nhấn “Bài viết mới” để bắt đầu.'))])
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
                          itemCount: _articles.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 8),
                          itemBuilder: (context, index) {
                            final item = _articles[index];
                            final published = item['status'] == 'published';
                            return Card(
                              child: ListTile(
                                title: Text(item['title']?.toString() ?? ''),
                                subtitle: Text('${item['category']} • ${published ? 'Đã xuất bản' : 'Bản nháp'}'),
                                leading: Icon(published ? Icons.public : Icons.edit_note, color: published ? Colors.green : Colors.orange),
                                onTap: () => _editArticle(item),
                                trailing: IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => _deleteArticle(item)),
                              ),
                            );
                          },
                        ),
                ),
    );
  }
}

class PublishedLifeArticles extends StatefulWidget {
  const PublishedLifeArticles({super.key});

  @override
  State<PublishedLifeArticles> createState() => _PublishedLifeArticlesState();
}

class _PublishedLifeArticlesState extends State<PublishedLifeArticles> {
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final client = SupabaseSocialService.instance.client;
    if (client == null) { if (mounted) setState(() => _loading = false); return; }
    try {
      final rows = await client.from('life_articles').select('id,title,excerpt,body,category,cover_image_url,published_at').eq('status', 'published').order('published_at', ascending: false);
      if (mounted) setState(() { _items = List<Map<String, dynamic>>.from(rows); _loading = false; });
    } catch (_) { if (mounted) setState(() => _loading = false); }
  }

  void _open(Map<String, dynamic> item) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => _LifeArticleReader(article: item)));
  }

  @override
  Widget build(BuildContext context) {
    if (_loading || _items.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(bottom: 10),
          child: Text('Bài viết mới từ MINAMI', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        ),
        ..._items.map((item) => Card(
          margin: const EdgeInsets.only(bottom: 10),
          child: ListTile(
            leading: const CircleAvatar(child: Icon(Icons.article_outlined)),
            title: Text(item['title']?.toString() ?? ''),
            subtitle: Text('${item['category']} • ${item['excerpt'] ?? ''}', maxLines: 2, overflow: TextOverflow.ellipsis),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _open(item),
          ),
        )),
      ],
    );
  }
}

class _LifeArticleReader extends StatelessWidget {
  final Map<String, dynamic> article;
  const _LifeArticleReader({required this.article});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(article['category']?.toString() ?? 'Cuộc sống Nhật Bản')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(article['title']?.toString() ?? '', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            if ((article['excerpt'] ?? '').toString().isNotEmpty) Text(article['excerpt'].toString(), style: Theme.of(context).textTheme.titleMedium),
            const Divider(height: 28),
            SelectableText(article['body']?.toString() ?? '', style: const TextStyle(fontSize: 16, height: 1.7)),
          ],
        ),
      ),
    );
  }
}
