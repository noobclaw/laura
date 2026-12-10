import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:integration_test/integration_test.dart';
import 'package:path_provider/path_provider.dart';
import 'package:photolift/main.dart' as app;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('trace face landmarks on the release fixtures', (tester) async {
    app.main();
    await tester.pump(const Duration(seconds: 2));
    await tester.runAsync(() async {
      final client = HttpClient();
      try {
        final request = await client.getUrl(Uri.parse('http://127.0.0.1:8765/test/face.png'));
        final response = await request.close();
        expect(response.statusCode, 200);
        final portrait = img.decodePng(await consolidateHttpClientResponseBytes(response))!;
        final group = img.Image(width: portrait.width * 2, height: portrait.height);
        img.compositeImage(group, portrait, dstX: 0, dstY: 0);
        img.compositeImage(group, img.flipHorizontal(img.Image.from(portrait)), dstX: portrait.width, dstY: 0);
        final small = img.copyResize(portrait, width: 520);
        final directory = await getTemporaryDirectory();
        const channel = MethodChannel('photolift/upscale');
        expect(await channel.invokeMapMethod<String, dynamic>('capabilities'), isNotEmpty);
        for (final entry in {
          'portrait.png': img.encodePng(portrait),
          'portrait.jpg': img.encodeJpg(portrait, quality: 92),
          'small.jpg': img.encodeJpg(small, quality: 92),
          'group.jpg': img.encodeJpg(group, quality: 92),
          'portrait-repeat.png': img.encodePng(portrait),
          'group-repeat.jpg': img.encodeJpg(group, quality: 92),
        }.entries) {
          final file = File('${directory.path}/${entry.key}');
          await file.writeAsBytes(entry.value);
          final rows = await channel.invokeListMethod<String>('diagnoseFaceLandmarks', {'path': file.path});
          expect(rows, isNotEmpty);
          for (final line in rows!) {
            debugPrint('${entry.key}: $line');
          }
        }
      } finally {
        client.close();
      }
    });
  });
}
