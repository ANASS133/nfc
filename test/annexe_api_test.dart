import 'dart:convert';

import 'package:annex/models/annexe_api_models.dart';
import 'package:annex/models/cnie_ocr_models.dart';
import 'package:annex/services/annexe_api_service.dart';
import 'package:annex/services/annexe_controller.dart';
import 'package:annex/services/annexe_token_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  http.Response jsonResponse(
    Object body,
    int status, {
    Map<String, String>? headers,
  }) {
    return http.Response.bytes(
      utf8.encode(jsonEncode(body)),
      status,
      headers: {'content-type': 'application/json; charset=utf-8', ...?headers},
    );
  }

  group('AnnexeApiService Contract 1.2.0', () {
    test(
      'testConnection treats 401 not_signed_in as verified reachable server',
      () async {
        final client = MockClient((req) async {
          expect(req.method, 'GET');
          expect(req.url.path, '/api/auth/me');
          return http.Response(
            jsonEncode({
              'status': 401,
              'code': 'not_signed_in',
              'title': 'Unauthorized',
              'requestId': 'R-CONN-1',
            }),
            401,
            headers: {'content-type': 'application/problem+json'},
          );
        });

        final api = AnnexeApiService(httpClient: client);
        final res = await api.testConnection();
        expect(res.reachable, isTrue);
        expect(res.currentUser, isNull);
        expect(res.detail, contains('not_signed_in'));
      },
    );

    test('login uses client=mobile, stores Bearer token, and sends Authorization header', () async {
      String? capturedAuthHeader;
      Map<String, dynamic>? capturedLoginBody;

      final client = MockClient((req) async {
        if (req.url.path == '/api/auth/login') {
          capturedLoginBody = jsonDecode(req.body) as Map<String, dynamic>;
          return http.Response(
            jsonEncode({
              'user': {
                'id': 'U1',
                'username': 'reception1',
                'name': 'Reception One',
                'roles': ['reception'],
                'officeId': 'annexe-1',
                'quartierIds': <String>[],
                'sectorIds': <String>[],
                'active': true,
                'version': 1,
                'mustChangePassword': false,
              },
              'expiresAt': '2026-12-25T01:00:00Z',
              'token': 'MOBILE-BEARER-TOKEN-123',
            }),
            200,
          );
        }
        if (req.url.path == '/api/territory/offices') {
          capturedAuthHeader = req.headers['Authorization'];
          return jsonResponse({
            'items': [
              {
                'id': 'annexe-1',
                'name': {'ar': 'الملحقة 1', 'fr': 'Annexe 1'},
                'version': 1,
              },
            ],
          }, 200);
        }
        if (req.url.path == '/api/territory/quartiers') {
          return jsonResponse({
            'items': [
              {
                'id': 'q-1a',
                'officeId': 'annexe-1',
                'name': {'ar': 'الحي 1', 'fr': 'Quartier 1A'},
                'covered': true,
              },
            ],
          }, 200);
        }
        return http.Response('{}', 404);
      });

      final store = MemoryAnnexeTokenStore();
      final controller = AnnexeController(
        apiService: AnnexeApiService(httpClient: client),
        tokenStore: store,
      );

      final ok = await controller.login(
        username: 'reception1',
        password: 'demo-password',
      );
      expect(ok, isTrue);
      expect(capturedLoginBody?['client'], 'mobile');
      expect(await store.readToken(), 'MOBILE-BEARER-TOKEN-123');
      expect(capturedAuthHeader, 'Bearer MOBILE-BEARER-TOKEN-123');
      expect(controller.offices.length, 1);
      expect(controller.quartiers.length, 1);
      controller.dispose();
    });

    test('translates RFC 7807 problem codes, fields, Retry-After, and 501 planned routes', () async {
      final client = MockClient((req) async {
        if (req.url.path == '/api/auth/login') {
          return http.Response(
            jsonEncode({
              'status': 429,
              'code': 'too_many_attempts',
              'title': 'Too Many Requests',
              'requestId': 'REQ-429',
            }),
            429,
            headers: {
              'content-type': 'application/problem+json',
              'retry-after': '30',
            },
          );
        }
        if (req.url.path == '/api/kiosk/lookup') {
          return http.Response(
            jsonEncode({
              'status': 501,
              'code': 'not_implemented',
              'title': 'Not Implemented',
              'requestId': 'REQ-501',
            }),
            501,
            headers: {'content-type': 'application/problem+json'},
          );
        }
        return http.Response('{}', 500);
      });

      final api = AnnexeApiService(httpClient: client);

      await expectLater(
        api.login(username: 'reception1', password: 'wrong'),
        throwsA(
          isA<AnnexeProblem>()
              .having((p) => p.status, 'status', 429)
              .having((p) => p.retryAfterSeconds, 'retryAfter', 30)
              .having((p) => p.userMessage, 'msg', contains('30 seconds'))
              .having((p) => p.userMessage, 'requestId', contains('REQ-429')),
        ),
      );

      await expectLater(
        api.kioskLookup('AB123456'),
        throwsA(
          isA<AnnexeProblem>()
              .having((p) => p.isNotImplemented, '501', isTrue)
              .having((p) => p.userMessage, 'msg', contains('planned')),
        ),
      );
    });

    test('handles PATCH /api/citizens/{id} optimistic version and reloads on 409 changed', () async {
      var version = 2;
      final client = MockClient((req) async {
        if (req.method == 'GET' && req.url.path == '/api/citizens/citizen-1') {
          return jsonResponse({
            'id': 'citizen-1',
            'cin': 'W12345',
            'name': {
              'ar': {'first': 'سارة', 'last': 'العلمي'},
              'fr': {'first': 'Sara', 'last': 'Alami'},
            },
            'birth': {'date': '1990-04-12', 'place': 'Settat'},
            'gender': 'f',
            'address': {'quartierId': 'q-1a', 'fr': '12 rue des Roses'},
            'officeId': 'annexe-1',
            'source': 'reception',
            'version': version,
          }, 200);
        }
        if (req.method == 'PATCH' &&
            req.url.path == '/api/citizens/citizen-1') {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          if (body['version'] != version) {
            return http.Response(
              jsonEncode({
                'status': 409,
                'code': 'changed',
                'title': 'Conflict',
              }),
              409,
            );
          }
          version = 3;
          return http.Response(
            jsonEncode({'status': 409, 'code': 'changed', 'title': 'Conflict'}),
            409,
          );
        }
        return http.Response('{}', 404);
      });

      final controller = AnnexeController(
        apiService: AnnexeApiService(httpClient: client),
        tokenStore: MemoryAnnexeTokenStore(),
      );

      await controller.loadCitizenById('citizen-1');
      expect(controller.loadedCitizen?.version, 2);

      final updated = await controller.patchLoadedCitizenAddress(
        quartierId: 'q-1a',
        addressFr: '14 rue des Roses',
      );
      expect(updated, isFalse);
      expect(controller.lastProblem?.isVersionConflict, isTrue);
      // Controller re-read the updated citizen version automatically on 409 changed
      expect(controller.loadedCitizen?.version, 3);
      controller.dispose();
    });

    test('maps CnieDocumentRecord to Contract 1.2.0 CitizenInput and respects idType labels', () {
      const cnie = CnieDocumentRecord(
        cinNumber: 'AB123456',
        firstNameFr: 'YOUSSEF',
        lastNameFr: 'BENALI',
        firstNameAr: 'يوسف',
        lastNameAr: 'بنعلي',
        birthDate: '1995-05-14',
        birthPlaceFr: 'SETTAT',
        gender: 'M',
        address: '14 RUE MOHAMMED V',
      );

      final draft = AnnexeCitizenDraft.fromCnieRecord(
        cnie,
        quartierId: 'q-1a',
        phone: '+212600000000',
      );
      final payload = draft.toJson();
      expect(payload['cin'], 'AB123456');
      expect(payload['gender'], 'm');
      expect((payload['name'] as Map)['ar'], {
        'first': 'يوسف',
        'last': 'بنعلي',
      });
      expect((payload['name'] as Map)['fr'], {
        'first': 'YOUSSEF',
        'last': 'BENALI',
      });
      expect(payload['birth'], {'date': '1995-05-14', 'place': 'SETTAT'});
      expect(payload['address'], {
        'quartierId': 'q-1a',
        'fr': '14 RUE MOHAMMED V',
      });

      // Contract 1.2.0 idType labeling (optional cin)
      final noCinCitizen = AnnexeCitizen.fromJson({
        'id': 'C9',
        'idType': 'none',
        'idNumber': 'EC-2026-44',
        'name': {
          'ar': {'first': 'أمين', 'last': 'بناني'},
          'fr': {'first': 'Amine', 'last': 'Bennani'},
        },
        'birth': {'date': '2000-01-01', 'place': 'Settat'},
        'gender': 'm',
        'address': {'quartierId': 'q-1a'},
        'officeId': 'annexe-1',
        'source': 'reception',
        'version': 1,
      });
      expect(noCinCitizen.cin, isNull);
      expect(noCinCitizen.identityLabel, 'Civil Registry Number');
      expect(noCinCitizen.displayIdentityNumber, 'EC-2026-44');
    });
  });
}
