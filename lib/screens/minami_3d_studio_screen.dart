import 'package:material_ui/material_ui.dart';

class Minami3DStudioScreen extends StatelessWidget {
  const Minami3DStudioScreen({super.key});

  @override
  Widget build(BuildContext context) {
    const brand = Color(0xFF963D43);
    final steps = <({IconData icon, String title, String detail})>[
      (
        icon: Icons.photo_camera_back_outlined,
        title: '1. Gửi ảnh tham khảo',
        detail: 'Chọn ảnh chân dung, thú cưng hoặc vật thể bạn muốn lưu giữ thành mô hình.',
      ),
      (
        icon: Icons.view_in_ar_rounded,
        title: '2. Tạo mẫu 3D',
        detail: 'MINAMI định hướng chuyển ảnh thành mô hình 3D và gửi bản xem trước để bạn duyệt.',
      ),
      (
        icon: Icons.tune_rounded,
        title: '3. Chọn kiểu dáng và kích thước',
        detail: 'Tùy chỉnh phong cách, chiều cao, màu sắc và mức độ chi tiết phù hợp.',
      ),
      (
        icon: Icons.print_rounded,
        title: '4. Báo giá và in 3D',
        detail: 'Xác nhận mẫu, chi phí và thời gian trước khi tiến hành in.',
      ),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('MINAMI 3D STUDIO'),
        backgroundColor: brand,
        foregroundColor: Colors.white,
      ),
      body: Container(
        color: const Color(0xFFFAF8F6),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF963D43), Color(0xFF592D35)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(22),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.view_in_ar_rounded, color: Colors.white, size: 42),
                  const SizedBox(height: 14),
                  const Text(
                    'Biến khoảnh khắc thành vật phẩm 3D',
                    style: TextStyle(color: Colors.white, fontSize: 23, fontWeight: FontWeight.bold, height: 1.25),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Từ một bức ảnh đến mô hình thu nhỏ mang dấu ấn riêng của bạn.',
                    style: TextStyle(color: Colors.white.withOpacity(0.92), fontSize: 15, height: 1.5),
                  ),
                  const SizedBox(height: 18),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.16),
                      borderRadius: BorderRadius.circular(30),
                      border: Border.all(color: Colors.white24),
                    ),
                    child: const Text(
                      'SẮP RA MẮT • ĐANG PHÁT TRIỂN',
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12, letterSpacing: 0.4),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'MINAMI 3D sẽ có gì?',
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold, color: Color(0xFF713238)),
            ),
            const SizedBox(height: 8),
            const Text(
              'Dịch vụ dự kiến dành cho những món quà và kỷ vật cá nhân: mô hình nhân vật, chân dung thu nhỏ, thú cưng và vật phẩm theo yêu cầu.',
              style: TextStyle(fontSize: 14, height: 1.55, color: Colors.black87),
            ),
            const SizedBox(height: 18),
            ...steps.map(
              (step) => Card(
                elevation: 0,
                margin: const EdgeInsets.only(bottom: 10),
                color: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(15),
                  side: const BorderSide(color: Color(0xFFEDE4E1)),
                ),
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  leading: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(color: const Color(0xFFFFF0EE), borderRadius: BorderRadius.circular(12)),
                    child: Icon(step.icon, color: brand),
                  ),
                  title: Text(step.title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 5),
                    child: Text(step.detail, style: const TextStyle(height: 1.45, fontSize: 13)),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF0EE),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFF0D2CE)),
              ),
              child: const Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.info_outline_rounded, color: brand),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Hiện MINAMI 3D chưa nhận đơn và chưa xử lý ảnh tự động. Khi cộng đồng phát triển đủ lớn, chúng tôi sẽ hoàn thiện quy trình tạo mẫu, duyệt bản 3D, báo giá và in sản phẩm.',
                      style: TextStyle(fontSize: 13, height: 1.5, color: Color(0xFF68494B)),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            const Center(
              child: Text('MINAMI • Học hỏi hôm nay, sáng tạo ngày mai',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.black54, fontSize: 12)),
            ),
          ],
        ),
      ),
    );
  }
}
