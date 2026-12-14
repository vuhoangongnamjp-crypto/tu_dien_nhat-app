import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class UserAccountProfile {
  final String name;
  final String emailOrHandle;
  final String provider;
  final String jlptGoal;

  const UserAccountProfile({
    required this.name,
    required this.emailOrHandle,
    required this.provider,
    this.jlptGoal = 'N2',
  });

  Map<String, dynamic> toJson() => {
        'name': name,
        'emailOrHandle': emailOrHandle,
        'provider': provider,
        'jlptGoal': jlptGoal,
      };

  factory UserAccountProfile.fromJson(Map<String, dynamic> json) =>
      UserAccountProfile(
        name: (json['name'] ?? 'Người học tiếng Nhật').toString(),
        emailOrHandle: (json['emailOrHandle'] ?? '').toString(),
        provider: (json['provider'] ?? 'Tài khoản').toString(),
        jlptGoal: (json['jlptGoal'] ?? 'N2').toString(),
      );
}

class AccountStore {
  static const String _storageKey = 'nhatnguminami_user_account_v1';

  static Future<UserAccountProfile?> loadProfile() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw == null || raw.isEmpty) return null;
      final decoded = json.decode(raw);
      if (decoded is Map<String, dynamic>) {
        return UserAccountProfile.fromJson(decoded);
      }
    } catch (_) {}
    return null;
  }

  static Future<void> saveProfile(UserAccountProfile profile) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_storageKey, json.encode(profile.toJson()));
    } catch (_) {}
  }

  static Future<void> clearProfile() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_storageKey);
    } catch (_) {}
  }
}

class _SocialProviderItem {
  final String id;
  final String label;
  final IconData icon;
  final Color color;

  const _SocialProviderItem({
    required this.id,
    required this.label,
    required this.icon,
    required this.color,
  });
}

class AccountAuthDialog extends StatefulWidget {
  final UserAccountProfile? currentProfile;
  const AccountAuthDialog({super.key, this.currentProfile});

  @override
  State<AccountAuthDialog> createState() => _AccountAuthDialogState();
}

class _AccountAuthDialogState extends State<AccountAuthDialog> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _contactController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  bool _isRegisterMode = true;
  String _selectedProvider = 'Gmail';
  String _selectedGoal = 'N2';
  String? _errorText;

  static const List<_SocialProviderItem> _providers = [
    _SocialProviderItem(
      id: 'Gmail',
      label: 'Gmail',
      icon: Icons.mail,
      color: Color(0xFFDC2626),
    ),
    _SocialProviderItem(
      id: 'Facebook',
      label: 'Facebook',
      icon: Icons.facebook,
      color: Color(0xFF1D4ED8),
    ),
    _SocialProviderItem(
      id: 'TikTok',
      label: 'TikTok',
      icon: Icons.music_note,
      color: Color(0xFF111827),
    ),
    _SocialProviderItem(
      id: 'LINE',
      label: 'LINE',
      icon: Icons.chat_bubble,
      color: Color(0xFF16A34A),
    ),
  ];

  @override
  void initState() {
    super.initState();
    if (widget.currentProfile != null) {
      _nameController.text = widget.currentProfile!.name;
      _contactController.text = widget.currentProfile!.emailOrHandle;
      _selectedProvider = widget.currentProfile!.provider;
      _selectedGoal = widget.currentProfile!.jlptGoal;
      _isRegisterMode = false;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _contactController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _createFacebookProfileLocally() async {
    final typedHandle = _contactController.text.trim();
    final typedName = _nameController.text.trim();
    final profile = UserAccountProfile(
      name: typedName.isNotEmpty ? typedName : 'Học viên Facebook',
      emailOrHandle: typedHandle.isNotEmpty
          ? typedHandle
          : 'facebook_linked@member.local',
      provider: 'Facebook',
      jlptGoal: _selectedGoal,
    );
    await AccountStore.saveProfile(profile);
    if (mounted) {
      Navigator.of(context).pop(profile);
    }
  }

  Future<void> _createProviderProfileLocally(String providerName) async {
    final typedHandle = _contactController.text.trim();
    final typedName = _nameController.text.trim();
    final String fallbackHandle;
    switch (providerName) {
      case 'Gmail':
        fallbackHandle = 'gmail_linked@member.local';
        break;
      case 'TikTok':
        fallbackHandle = 'tiktok_linked@member.local';
        break;
      case 'LINE':
        fallbackHandle = 'line_linked@member.local';
        break;
      case 'Facebook':
      default:
        fallbackHandle = 'facebook_linked@member.local';
        break;
    }

    final profile = UserAccountProfile(
      name: typedName.isNotEmpty ? typedName : 'Học viên $providerName',
      emailOrHandle: typedHandle.isNotEmpty ? typedHandle : fallbackHandle,
      provider: providerName,
      jlptGoal: _selectedGoal,
    );
    await AccountStore.saveProfile(profile);
    if (mounted) {
      Navigator.of(context).pop(profile);
    }
  }

  Future<void> _submitForm() async {
    final name = _nameController.text.trim();
    final contact = _contactController.text.trim();
    final pass = _passwordController.text;

    if (contact.isEmpty) {
      setState(() => _errorText = 'Vui lòng nhập email, số điện thoại hoặc tên tài khoản.');
      return;
    }
    if (_isRegisterMode && name.isEmpty) {
      setState(() => _errorText = 'Vui lòng nhập tên hiển thị để tạo tài khoản.');
      return;
    }
    if (pass.isNotEmpty && pass.length < 4) {
      setState(() => _errorText = 'Mật khẩu nên có ít nhất 4 ký tự.');
      return;
    }

    final displayName = name.isNotEmpty
        ? name
        : contact.split('@').first.replaceAll('.', ' ');

    final profile = UserAccountProfile(
      name: displayName,
      emailOrHandle: contact,
      provider: _selectedProvider,
      jlptGoal: _selectedGoal,
    );
    await AccountStore.saveProfile(profile);
    if (mounted) {
      Navigator.of(context).pop(profile);
    }
  }

  Future<void> _loginWithSocial(String providerName) async {
    final typed = _contactController.text.trim();
    final nameTyped = _nameController.text.trim();
    final handle = typed.isNotEmpty
        ? typed
        : '${providerName.toLowerCase().replaceAll(' ', '')}_user@member.local';
    final displayName = nameTyped.isNotEmpty
        ? nameTyped
        : 'Học viên $providerName';

    final profile = UserAccountProfile(
      name: displayName,
      emailOrHandle: handle,
      provider: providerName,
      jlptGoal: _selectedGoal,
    );
    await AccountStore.saveProfile(profile);
    if (mounted) {
      Navigator.of(context).pop(profile);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(_isRegisterMode ? 'Tạo tài khoản mới' : 'Đăng nhập tài khoản'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: ChoiceChip(
                    label: const Text('Tạo tài khoản'),
                    selected: _isRegisterMode,
                    onSelected: (_) => setState(() {
                      _isRegisterMode = true;
                      _errorText = null;
                    }),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ChoiceChip(
                    label: const Text('Đăng nhập'),
                    selected: !_isRegisterMode,
                    onSelected: (_) => setState(() {
                      _isRegisterMode = false;
                      _errorText = null;
                    }),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            const Text(
              'Chọn kênh liên kết nhanh:',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _providers.map((p) {
                final bool selected = _selectedProvider == p.id;
                return OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(
                      color: selected ? p.color : const Color(0xFFD1D5DB),
                      width: selected ? 1.8 : 1,
                    ),
                    foregroundColor: p.color,
                  ),
                  onPressed: () => _loginWithSocial(p.id),
                  icon: Icon(p.icon, size: 17),
                  label: Text(p.label, style: const TextStyle(fontSize: 12.5)),
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
            const SizedBox(height: 8),
            const Text(
              'Tạo tài khoản liên kết nhanh tại chỗ (không mở tab mới):',
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                ActionChip(
                  avatar: const Icon(Icons.facebook, size: 16, color: Color(0xFF1D4ED8)),
                  label: const Text('Facebook', style: TextStyle(fontSize: 12)),
                  onPressed: () => _createProviderProfileLocally('Facebook'),
                ),
                ActionChip(
                  avatar: const Icon(Icons.mail, size: 16, color: Color(0xFFDC2626)),
                  label: const Text('Gmail', style: TextStyle(fontSize: 12)),
                  onPressed: () => _createProviderProfileLocally('Gmail'),
                ),
                ActionChip(
                  avatar: const Icon(Icons.music_note, size: 16, color: Color(0xFF111827)),
                  label: const Text('TikTok', style: TextStyle(fontSize: 12)),
                  onPressed: () => _createProviderProfileLocally('TikTok'),
                ),
                ActionChip(
                  avatar: const Icon(Icons.chat_bubble, size: 16, color: Color(0xFF16A34A)),
                  label: const Text('LINE', style: TextStyle(fontSize: 12)),
                  onPressed: () => _createProviderProfileLocally('LINE'),
                ),
              ],
            ),
            const SizedBox(height: 10),
            const Divider(),
            const SizedBox(height: 8),
            if (_isRegisterMode) ...[
              TextField(
                controller: _nameController,
                decoration: const InputDecoration(
                  labelText: 'Tên hiển thị',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 10),
            ],
            TextField(
              controller: _contactController,
              decoration: const InputDecoration(
                labelText: 'Email / ID Gmail, Facebook, TikTok hoặc LINE',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _passwordController,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Mật khẩu (tùy chọn)',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              initialValue: _selectedGoal,
              decoration: const InputDecoration(
                labelText: 'Mục tiêu cấp độ',
                border: OutlineInputBorder(),
                isDense: true,
              ),
              items: const [
                DropdownMenuItem(value: 'N5', child: Text('JLPT N5')),
                DropdownMenuItem(value: 'N4', child: Text('JLPT N4')),
                DropdownMenuItem(value: 'N3', child: Text('JLPT N3')),
                DropdownMenuItem(value: 'N2', child: Text('JLPT N2')),
                DropdownMenuItem(value: 'N1', child: Text('JLPT N1')),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _selectedGoal = v);
              },
            ),
            if (_errorText != null) ...[
              const SizedBox(height: 8),
              Text(
                _errorText!,
                style: const TextStyle(color: Color(0xFFDC2626), fontSize: 12),
              ),
            ],
            const SizedBox(height: 8),
            const Text(
              'Lưu ý: Nút Gmail/Facebook/TikTok/LINE lưu hồ sơ đăng nhập cục bộ để dùng ngay; khi nối OAuth thật, hãy cấu hình Redirect URI cho từng nền tảng.',
              style: TextStyle(fontSize: 11.5, color: Color(0xFF6B7280)),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Đóng'),
        ),
        FilledButton(
          onPressed: _submitForm,
          child: Text(_isRegisterMode ? 'Tạo tài khoản' : 'Đăng nhập'),
        ),
      ],
    );
  }
}
