import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:foodcal_ai/domain/pembaruan.dart';
import 'package:foodcal_ai/services/pembaruan_service.dart';

class _PlatformPalsu implements PlatformPembaruan {
  const _PlatformPalsu();

  @override
  Future<InfoAplikasi?> ambilInfoAplikasi() async => null;

  @override
  Future<bool> bukaIzinPasangApk() async => true;

  @override
  Future<bool> cekIzinPasangApk() async => true;

  @override
  Future<void> hapusCachePembaruan() async {}

  @override
  Future<HasilPasangApk> pasangApk(String path) async =>
      HasilPasangApk.diluncurkan;
}

void main() {
  group('VersiSemver', () {
    test('mengurai versi dengan prefix v dan build number', () {
      final v1 = VersiSemver.cobaUrai('v1.8.0+19');
      final v2 = VersiSemver.cobaUrai('1.10.0');
      final v3 = VersiSemver.cobaUrai('v1.9.2');
      expect(v1, isNotNull);
      expect(v1!.label, '1.8.0');
      expect(v1.build, 19);
      expect(v2!.lebihBaruDari(v3!), isTrue);
      expect(v3.lebihBaruDari(v1), isTrue);
    });

    test('membandingkan versi sama dengan tepat', () {
      final a = VersiSemver.cobaUrai('v1.8.0')!;
      final b = VersiSemver.cobaUrai('1.8.0')!;
      expect(a.lebihBaruDari(b), isFalse);
      expect(b.lebihBaruDari(a), isFalse);
      expect(a, equals(b));
    });

    test('mengembalikan null untuk tag tidak valid', () {
      expect(VersiSemver.cobaUrai(''), isNull);
      expect(VersiSemver.cobaUrai('nightly'), isNull);
      expect(VersiSemver.cobaUrai('v1'), isNull);
    });
  });

  group('pilihAsetApk & uraiRilisGitHub', () {
    const asetLengkap = <AsetRilis>[
      AsetRilis(
        nama: 'FoodCalAI-1.9.0-arm64-v8a.apk',
        urlUnduh: 'https://example.com/arm64.apk',
        ukuranBytes: 25000000,
      ),
      AsetRilis(
        nama: 'FoodCalAI-1.9.0-armeabi-v7a.apk',
        urlUnduh: 'https://example.com/arm32.apk',
        ukuranBytes: 22000000,
      ),
      AsetRilis(
        nama: 'FoodCalAI-1.9.0-universal.apk',
        urlUnduh: 'https://example.com/universal.apk',
        ukuranBytes: 42000000,
      ),
      AsetRilis(
        nama: 'SHA256SUMS.txt',
        urlUnduh: 'https://example.com/SHA256SUMS.txt',
        ukuranBytes: 256,
      ),
    ];

    test('memilih APK sesuai ABI utama perangkat', () {
      expect(
        pilihAsetApk(asetLengkap, ['arm64-v8a', 'armeabi-v7a'])?.nama,
        'FoodCalAI-1.9.0-arm64-v8a.apk',
      );
      expect(
        pilihAsetApk(asetLengkap, ['armeabi-v7a'])?.nama,
        'FoodCalAI-1.9.0-armeabi-v7a.apk',
      );
      expect(
        pilihAsetApk(asetLengkap, ['x86_64'])?.nama,
        'FoodCalAI-1.9.0-universal.apk',
      );
    });

    test('mengenali penamaan arm32 dan arm64', () {
      const asetLama = <AsetRilis>[
        AsetRilis(
          nama: 'FoodCalAI-1.7.0-arm32.apk',
          urlUnduh: 'https://example.com/arm32.apk',
          ukuranBytes: 20000000,
        ),
        AsetRilis(
          nama: 'FoodCalAI-1.7.0-arm64.apk',
          urlUnduh: 'https://example.com/arm64.apk',
          ukuranBytes: 23000000,
        ),
      ];
      expect(
        pilihAsetApk(asetLama, ['arm64-v8a'])?.nama,
        'FoodCalAI-1.7.0-arm64.apk',
      );
      expect(
        pilihAsetApk(asetLama, ['armeabi-v7a'])?.nama,
        'FoodCalAI-1.7.0-arm32.apk',
      );
      expect(pilihAsetApk(asetLama, ['x86_64']), isNull);
    });

    test('mengabaikan draft dan prerelease pada JSON GitHub', () {
      final jsonDraft = <String, dynamic>{
        'tag_name': 'v1.9.0',
        'draft': true,
        'prerelease': false,
        'assets': [
          {
            'name': 'FoodCalAI-1.9.0-universal.apk',
            'browser_download_url': 'https://example.com/app.apk',
            'size': 1024,
          },
        ],
      };
      expect(uraiRilisGitHub(jsonDraft, ['arm64-v8a']), isNull);

      final jsonValid = <String, dynamic>{
        'tag_name': 'v1.9.0',
        'name': 'FoodCal AI v1.9.0',
        'body': 'Pembaruan model dan UI.',
        'html_url': 'https://github.com/rakasyau/foodcal-ai/releases/tag/v1.9.0',
        'draft': false,
        'prerelease': false,
        'assets': [
          {
            'name': 'FoodCalAI-1.9.0-arm64-v8a.apk',
            'browser_download_url': 'https://example.com/arm64.apk',
            'size': 25165824,
          },
        ],
      };
      final rilis = uraiRilisGitHub(jsonValid, ['arm64-v8a']);
      expect(rilis, isNotNull);
      expect(rilis!.versi.label, '1.9.0');
      expect(rilis.catatan, 'Pembaruan model dan UI.');
      expect(rilis.asetApk.nama, 'FoodCalAI-1.9.0-arm64-v8a.apk');
    });
  });

  group('PembaruanService HTTP & cache', () {
    late HttpServer server;
    late Directory tempDir;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('foodcal_update_test_');
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    });

    tearDown(() async {
      await server.close(force: true);
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('memeriksa rilis terbaru dan mengunduh APK ke cache', () async {
      final isiApk = List<int>.generate(4096, (i) => i % 256);
      server.listen((req) async {
        if (req.uri.path == '/releases/latest') {
          req.response.statusCode = HttpStatus.ok;
          req.response.headers.contentType = ContentType.json;
          req.response.write(
            jsonEncode({
              'tag_name': 'v1.9.0',
              'name': 'FoodCal AI v1.9.0',
              'body': '- Performa lebih cepat',
              'html_url': 'https://example.com/releases/v1.9.0',
              'draft': false,
              'prerelease': false,
              'assets': [
                {
                  'name': 'FoodCalAI-1.9.0-arm64-v8a.apk',
                  'browser_download_url':
                      'http://127.0.0.1:${server.port}/apk/arm64.apk',
                  'size': isiApk.length,
                },
              ],
            }),
          );
        } else if (req.uri.path == '/apk/arm64.apk') {
          req.response.statusCode = HttpStatus.ok;
          req.response.contentLength = isiApk.length;
          req.response.add(isiApk);
        } else {
          req.response.statusCode = HttpStatus.notFound;
        }
        await req.response.close();
      });

      final service = PembaruanService(
        platform: _PlatformPalsu(),
        uriRilisTerbaru: Uri.parse(
          'http://127.0.0.1:${server.port}/releases/latest',
        ),
        direktoriCache: () async => tempDir,
      );

      final rilis = await service.periksaRilisTerbaru(
        infoAplikasi: const InfoAplikasi(
          versionName: '1.8.0',
          versionCode: 19,
          supportedAbis: ['arm64-v8a'],
        ),
      );
      expect(rilis, isNotNull);
      expect(rilis!.versi.label, '1.9.0');

      var terakhirDiterima = 0;
      final path = await service.unduhApk(
        rilis,
        onProgres: (diterima, total) {
          terakhirDiterima = diterima;
        },
        dibatalkan: () => false,
      );

      expect(File(path).existsSync(), isTrue);
      expect(File(path).lengthSync(), isiApk.length);
      expect(terakhirDiterima, isiApk.length);

      // Panggilan ulang saat file sudah utuh di cache langsung mengembalikan path.
      final pathCache = await service.unduhApk(
        rilis,
        onProgres: (_, _) {},
        dibatalkan: () => false,
      );
      expect(pathCache, path);
    });

    test('mengembalikan null jika versi lokal sudah terbaru', () async {
      server.listen((req) async {
        req.response.statusCode = HttpStatus.ok;
        req.response.write(
          jsonEncode({
            'tag_name': 'v1.8.0',
            'draft': false,
            'prerelease': false,
            'assets': [
              {
                'name': 'FoodCalAI-1.8.0-universal.apk',
                'browser_download_url': 'https://example.com/app.apk',
                'size': 1024,
              },
            ],
          }),
        );
        await req.response.close();
      });

      final service = PembaruanService(
        platform: _PlatformPalsu(),
        uriRilisTerbaru: Uri.parse(
          'http://127.0.0.1:${server.port}/releases/latest',
        ),
        direktoriCache: () async => tempDir,
      );

      final rilis = await service.periksaRilisTerbaru(
        infoAplikasi: const InfoAplikasi(
          versionName: '1.8.0',
          versionCode: 19,
          supportedAbis: ['arm64-v8a'],
        ),
      );
      expect(rilis, isNull);
    });

    test('membatalkan unduhan menghapus berkas sementara', () async {
      final potongan = List<int>.filled(1024, 7);
      server.listen((req) async {
        try {
          req.response.bufferOutput = false;
          req.response.statusCode = HttpStatus.ok;
          req.response.contentLength = 4096;
          for (var i = 0; i < 4; i++) {
            req.response.add(potongan);
            await req.response.flush();
            await Future<void>.delayed(const Duration(milliseconds: 40));
          }
          await req.response.close();
        } catch (_) {}
      });

      final service = PembaruanService(
        platform: _PlatformPalsu(),
        direktoriCache: () async => tempDir,
      );

      final rilis = InfoRilis(
        tag: 'v1.9.0',
        versi: VersiSemver.cobaUrai('1.9.0')!,
        namaRilis: 'v1.9.0',
        catatan: '',
        urlHalaman: '',
        asetApk: AsetRilis(
          nama: 'FoodCalAI-1.9.0-arm64-v8a.apk',
          urlUnduh: 'http://127.0.0.1:${server.port}/apk.apk',
          ukuranBytes: 4096,
        ),
      );

      var batal = false;
      await expectLater(
        service.unduhApk(
          rilis,
          onProgres: (diterima, _) {
            if (diterima > 0) batal = true;
          },
          dibatalkan: () => batal,
        ),
        throwsA(isA<UnduhanDibatalkanException>()),
      );

      final fileSementara = File(
        '${tempDir.path}/pembaruan/FoodCalAI-1.9.0-arm64-v8a.apk.part',
      );
      expect(fileSementara.existsSync(), isFalse);
    });
  });
}
