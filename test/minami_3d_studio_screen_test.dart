import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:tu_dien_nhat/features/studio_3d/minami_3d_api_client.dart';
import 'package:tu_dien_nhat/features/studio_3d/minami_3d_models.dart';
import 'package:tu_dien_nhat/screens/minami_3d_studio_screen.dart';

void main() {
  testWidgets(
      '3D studio shows human figure upload slots, shooting guide, options and disables generate without primary photo',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Minami3DStudioScreen()),
    );

    expect(find.text('MINAMI 3D STUDIO'), findsOneWidget);
    expect(find.text('1. Tải ảnh mẫu figure người thật'), findsOneWidget);
    expect(find.text('Ảnh chính (bắt buộc)'), findsOneWidget);
    expect(find.text('Ảnh phụ (tùy chọn)'), findsOneWidget);
    expect(find.text('Nghiêng 45°'), findsOneWidget);
    expect(find.text('Sau lưng'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Hướng dẫn chụp để giống người thật nhất'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining('Chụp chính diện, ngang tầm mắt'), findsOneWidget);
    expect(find.textContaining('Ánh sáng đều, nền đơn giản'), findsOneWidget);
    expect(find.textContaining('Không đeo kính râm/mũ'), findsOneWidget);
    expect(find.textContaining('tóc không che mặt'), findsOneWidget);
    expect(find.textContaining('duyệt dáng tổng thể'), findsOneWidget);
    expect(find.textContaining('trước khi in resin'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('minami-3d-generate-btn')),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    expect(find.text('12cm'), findsOneWidget);
    expect(find.text('15cm'), findsOneWidget);
    expect(find.text('20cm'), findsOneWidget);
    expect(find.text('Giống người thật'), findsOneWidget);
    expect(find.text('Stylized'), findsOneWidget);
    expect(find.byKey(const ValueKey('minami-3d-notes')), findsOneWidget);
    expect(find.byKey(const ValueKey('minami-3d-contact-channel')), findsOneWidget);
    expect(find.byKey(const ValueKey('minami-3d-contact-value')), findsOneWidget);

    final createButton = tester.widget<FilledButton>(
      find.byKey(const ValueKey('minami-3d-generate-btn')),
    );
    expect(createButton.onPressed, isNull);
    expect(tester.takeException(), isNull);
  });

  test('direct upload -> generate -> poll -> notify flow uses storage_key without base64',
      () async {
    final recordedRequests = <String>[];
    String? putContentType;
    int? putLength;
    Map<String, dynamic>? generateBody;
    Map<String, dynamic>? notifyBody;

    final mockHttp = MockClient((request) async {
      recordedRequests.add('${request.method} ${request.url.path}');
      if (request.url.path == '/api/3d/uploads/sign') {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        final role = body['role'];
        return http.Response(
          jsonEncode({
            'storage_key': 'uploads/MINAMI-3D-4821/${role}_abc123_photo.jpg',
            'upload_url': 'https://storage.example.com/signed/$role',
            'method': 'PUT',
            'headers': {'x-test': '1'},
            'expires_in': 900,
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      if (request.url.path == '/api/3d/generate') {
        generateBody = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({'job_id': 'job-99', 'status': 'queued', 'progress': 10}),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      if (request.url.path == '/api/3d/jobs/job-99') {
        return http.Response(
          jsonEncode({
            'job_id': 'job-99',
            'status': 'completed',
            'progress': 100,
            'glb_url': 'https://cdn.example.com/models/job-99.glb',
            'obj_url': 'https://cdn.example.com/models/job-99.obj',
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      if (request.url.path == '/api/3d/orders/notify') {
        notifyBody = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({'status': 'sent', 'order_code': 'MINAMI-3D-4821'}),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      return http.Response('not found', 404);
    });

    final progressEvents = <double>[];
    final client = Minami3DApiClient(
      apiBaseUrl: 'https://api.example.com',
      httpClient: mockHttp,
      directUploader: ({
        required Uri uploadUrl,
        required Uint8List bytes,
        required String method,
        required Map<String, String> headers,
        void Function(double progress)? onProgress,
        Duration timeout = const Duration(minutes: 5),
      }) async {
        expect(method, 'PUT');
        putContentType = headers['Content-Type'];
        putLength = bytes.length;
        onProgress?.call(0.5);
        progressEvents.add(0.5);
        onProgress?.call(1.0);
        progressEvents.add(1.0);
      },
    );

    final primaryBytes = Uint8List.fromList([1, 2, 3, 4]);
    final primaryKey = await client.directUploadImage(
      orderCode: 'MINAMI-3D-4821',
      role: 'primary',
      fileName: 'front.jpg',
      bytes: primaryBytes,
      fileSize: primaryBytes.length,
      onProgress: (_) {},
    );
    final secondaryKey = await client.directUploadImage(
      orderCode: 'MINAMI-3D-4821',
      role: 'secondary',
      fileName: 'side.jpg',
      bytes: primaryBytes,
      fileSize: primaryBytes.length,
      angle: Minami3DSecondaryAngle.side45,
    );

    expect(putContentType, 'image/jpeg');
    expect(putLength, 4);
    expect(progressEvents, [0.5, 1.0, 0.5, 1.0]);

    final created = await client.generateModel(
      Minami3DGenerateRequest(
        orderCode: 'MINAMI-3D-4821',
        primaryStorageKey: primaryKey,
        secondaryStorageKey: secondaryKey,
        secondaryAngle: Minami3DSecondaryAngle.side45,
        height: Minami3DHeight.cm20,
        style: Minami3DStyle.photorealisticHuman,
        notes: 'Giữ tóc sau gáy',
        contactChannel: Minami3DContactChannel.zalo,
        contactValue: '090-1234-5678',
      ),
    );
    expect(created.jobId, 'job-99');
    expect(generateBody?['primary_storage_key'], primaryKey);
    expect(generateBody?['secondary_storage_key'], secondaryKey);
    expect(generateBody?['secondary_angle'], 'side_45');
    expect(generateBody?['height_cm'], 20);
    expect(generateBody?['style'], 'photorealistic_human');
    expect(generateBody?.containsKey('image_base64'), isFalse);

    final status = await client.getJobStatus('job-99');
    expect(status.isCompleted, isTrue);
    expect(status.glbUrl, 'https://cdn.example.com/models/job-99.glb');
    expect(status.objUrl, 'https://cdn.example.com/models/job-99.obj');

    await client.notifyOrder(
      Minami3DOrderNotification(
        orderCode: 'MINAMI-3D-4821',
        jobId: status.jobId,
        primaryStorageKey: primaryKey,
        secondaryStorageKey: secondaryKey,
        secondaryAngle: Minami3DSecondaryAngle.side45,
        height: Minami3DHeight.cm20,
        style: Minami3DStyle.photorealisticHuman,
        notes: 'Giữ tóc sau gáy',
        contactChannel: Minami3DContactChannel.zalo,
        contactValue: '090-1234-5678',
        glbUrl: status.glbUrl,
        objUrl: status.objUrl,
      ),
    );
    expect(notifyBody?['order_code'], 'MINAMI-3D-4821');
    expect(notifyBody?['storage_key'], primaryKey);
    expect(notifyBody?['secondary_storage_key'], secondaryKey);
    expect(recordedRequests, [
      'POST /api/3d/uploads/sign',
      'POST /api/3d/uploads/sign',
      'POST /api/3d/generate',
      'GET /api/3d/jobs/job-99',
      'POST /api/3d/orders/notify',
    ]);
  });

  test('order code format and safe URI validation', () {
    final code = generateMinami3DOrderCode();
    expect(RegExp(r'^MINAMI-3D-\d{4}$').hasMatch(code), isTrue);
    expect(canPreview3DImageInline('portrait.jpg'), isTrue);
    expect(canPreview3DImageInline('scan.TIFF'), isFalse);
    expect(() => validateSafeHttpUri('javascript:alert(1)'), throwsFormatException);
    expect(validateSafeHttpUri('https://example.com/model.glb').scheme, 'https');
  });
}
