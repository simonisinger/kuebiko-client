import 'dart:convert';
import 'dart:io';

import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as io;
import 'package:shelf_router/shelf_router.dart';

/// Mock of the Kuebiko API (documentation/openapi.yaml of the server).

const String apiKey = '3fa85f64-5717-4562-b3fc-2c963f66afa6';
const String setupToken = 'setup-token';
const String jobId = '9b2b8f0e-5d0c-4a59-9a43-3d1b2c7e7f10';
const String convertId = '1c6f7a52-2d8e-4f0b-8f43-6a1d2e3b4c5d';
const String apiVersion = '0.1';

/// Every request the mock received, for assertions.
final List<Request> requests = [];
final List<dynamic> bodies = [];

Future<HttpServer> setupServer(Router app) async {
  final handler = Pipeline().addMiddleware(_validate()).addHandler(app.call);
  return await io.serve(handler, InternetAddress.loopbackIPv4, 4040);
}

Response json(Map<String, dynamic> data, [int status = 200]) => Response(
    status,
    body: jsonEncode({...data, 'code': status, 'version': '0.1'}),
    headers: {'Content-Type': 'application/json'}
);

Response error(int status, String message) => json({'message': message}, status);

Middleware _validate() => (Handler inner) => (Request request) async {
  requests.add(request);
  if (request.url.queryParameters['version'] != apiVersion) {
    return error(426, 'Wrong API Version in use, Need Upgrade!');
  }
  String path = '/' + request.url.path;
  if (path == '/v1/status' || path == '/v1/docs' || path == '/v1/password-forget') {
    return inner(request);
  }
  if (path == '/v1/api-key') {
    if (request.headers['authorization'] != 'Basic ' + base64.encode(utf8.encode('test@example.com:test'))) {
      return error(403, 'False Email or Password is in use');
    }
    return inner(request);
  }
  String? key = request.headers['x-api-key'];
  if (key == null) {
    return error(401, 'Unauthorized Access, please add Header X-API-Key');
  }
  if (path == '/v1/setup' ? key != setupToken : key != apiKey) {
    return error(403, 'Forbidden Key is in use');
  }
  return inner(request);
};

Future<Map<String, dynamic>> body(Request request) async {
  String raw = await request.readAsString();
  dynamic decoded = raw.isEmpty ? {} : jsonDecode(raw);
  bodies.add(decoded);
  return (decoded as Map).cast<String, dynamic>();
}

bool isInt(String? value) => value != null && int.tryParse(value) != null;

Map<String, dynamic> task([String status = 'waiting']) => {
  'id': jobId,
  'type': 'import',
  'status': status,
  'phase': null,
  'progress': 0,
  'library': 1,
  'book': null,
  'filename': 'pg84.epub',
  'format': null,
  'error': null,
  'result': null,
  'attempts': 0,
  'created_at': '2026-01-01T10:00:00+00:00',
  'updated_at': '2026-01-01T10:00:00+00:00'
};

const Map<String, dynamic> series = {
  'id': 1,
  'name': 'Frankenstein',
  'author': 'Mary Shelley',
  'description': null,
  'number_of_volumes': 2,
  'publisher': null,
  'language': 'en',
  'genre': ['Horror'],
  'age_rating': '12',
  'type': 'Light Novel',
  'locked': ['name', 'number_of_volume']
};

const List<Map<String, dynamic>> bookList = [
  {'id': 1, 'name': 'Frankenstein', 'path': 'lib/Frankenstein 01.epub', 'library': 1}
];

Router registerRoutes() {
  Router app = Router();

  app.get('/v1/status', (Request r) => json({
    'state': 'Running',
    'setup': true,
    'connections': {'mysql': 'environment', 'redis': null},
    'docs': {'de': 'http://localhost/docs/de/', 'en': 'http://localhost/docs/en/', 'api': 'http://localhost/docs/api'}
  }));
  app.get('/v1/api-key', (Request r) => json({'token': apiKey}));
  app.get('/v1/password-forget', (Request r) =>
      r.url.queryParameters['email'] == null ? error(422, 'email: required') : json({}));

  app.post('/v1/setup', (Request r) async {
    Map b = await body(r);
    if (b['url'] == null || b['admin'] is! Map || b['admin']['password'] == null) {
      return error(422, 'admin: required');
    }
    return json({'user': 1, 'settings': {}});
  });

  // user
  app.get('/v1/user', (Request r) => json({
    'user': {'id': 1, 'email': 'test@example.com', 'name': 'test', 'role': ['Admin'], 'anilist': {'name': 'ani'}}
  }));
  app.get('/v1/users', (Request r) => json({
    'users': [{'id': 1, 'name': 'test', 'email': 'test@example.com', 'role': ['Admin']}]
  }));
  app.post('/v1/user/create', (Request r) async {
    Map b = await body(r);
    if (b['role'] is! List) {
      return error(422, 'role: must be an array');
    }
    return json({'user': 2});
  });
  app.put('/v1/user/edit', (Request r) async {
    Map b = await body(r);
    if (b['password'] != 'test') {
      return error(403, 'password: wrong password');
    }
    if (b.containsKey('role')) {
      return error(422, 'role: prohibited');
    }
    return json({'user': 1});
  });
  app.put('/v1/user/<user>/edit', (Request r, String user) async {
    await body(r);
    return json({'user': int.parse(user)});
  });
  app.delete('/v1/user/delete', (Request r) =>
      r.url.queryParameters['password'] != 'test' ? error(403, 'password: wrong password') : json({'user': 1}));
  app.delete('/v1/user/<user>/delete', (Request r, String user) => json({'user': int.parse(user)}));
  app.get('/v1/devices', (Request r) => json({
    'devices': [{'id': 7, 'client': requests.last.headers['user-agent'], 'created': '2026-01-01T10:00:00+00:00'}]
  }));
  app.delete('/v1/token/delete', (Request r) => isInt(r.url.queryParameters['token'])
      ? json({'token': int.parse(r.url.queryParameters['token']!)})
      : error(422, 'token: required'));

  // books
  app.get('/v1/books', (Request r) => json({'books': bookList}));
  app.get('/v1/library/<library>/books', (Request r, String library) => json({'books': bookList}));
  app.get('/v1/series/<series>/books', (Request r, String series) => json({'books': bookList}));
  app.get('/v1/unread', (Request r) => json({'books': [{'id': 1, 'library': 1, 'name': 'Frankenstein'}]}));
  app.get('/v1/reading', (Request r) => json({'books': []}));
  app.get('/v1/finished', (Request r) => json({'books': []}));
  app.post('/v1/upload', (Request r) async {
    String raw = latin1.decode(await r.read().expand((e) => e).toList());
    if (!raw.contains('name="library"') || !raw.contains('name="book"')) {
      return error(422, 'book: required');
    }
    bodies.add(raw);
    return json({'jobId': jobId, 'bookname': 'pg84.epub'}, 202);
  });
  app.get('/v1/download', (Request r) {
    if (r.url.queryParameters['format'] == 'pdf') {
      return error(409, 'format: the book is not available as pdf, request PUT /v1/convert first');
    }
    return Response.ok(
        File('test/assets/pg84.epub').readAsBytesSync(),
        headers: {'Content-Type': 'application/epub+zip', 'Content-Disposition': 'attachment; filename="Frankenstein.epub"'}
    );
  });
  app.put('/v1/convert', (Request r) => json({
    'convertId': convertId,
    'status': 'waiting',
    'phase': null,
    'progress': 0,
    'format': r.url.queryParameters['format'],
    'error': null,
    'expires_at': null,
    'download_url': null
  }, 202));
  app.get('/v1/convert/status', (Request r) => json({
    'convertId': r.url.queryParameters['convertId'],
    'status': 'completed',
    'progress': 100,
    'format': 'pdf',
    'expires_at': '2026-01-08T10:00:00+00:00',
    'download_url': 'http://127.0.0.1:4040/v1/download?library=1&book=1&format=pdf&version=0.1'
  }));
  app.get('/v1/metadata', (Request r) => json({
    'book': {
      'name': 'Frankenstein',
      'author': 'Mary Shelley',
      'description': null,
      'series': {'id': 1, 'name': 'Frankenstein'},
      'number_of_volume': 1.5,
      'publisher': null,
      'language': 'en',
      'genre': ['Horror'],
      'tag': [],
      'age_rating': null,
      'release_date': '1818-01-01',
      'type': 'Light Novel',
      'locked': ['name']
    }
  }));
  app.put('/v1/update', (Request r) async {
    Map b = await body(r);
    if (b['library'] == null || b['book'] == null) {
      return error(422, 'book: required');
    }
    return json({'book': b['book'], 'path': 'lib/' + (b['name'] ?? 'Frankenstein') + '.epub'});
  });
  app.delete('/v1/delete', (Request r) => json({}));
  app.put('/v1/book/metadata', (Request r) => json({'jobId': jobId, 'status': 'waiting'}, 202));
  app.get('/v1/cover', (Request r) => Response.ok(
      File('test/assets/pg84.cover.medium.jpg').readAsBytesSync(),
      headers: {'Content-Type': 'image/jpeg'}
  ));
  app.get('/v1/<library>/<book>/progress', (Request r, String library, String book) =>
      json({'reading_page': 12, 'max_page': 150}));
  app.put('/v1/<library>/<book>/progress', (Request r, String library, String book) =>
      isInt(r.url.queryParameters['reading_page']) ? json({}) : error(422, 'reading_page: must be an integer'));

  // series
  app.get('/v1/series', (Request r) => json({'series': [series]}));
  app.get('/v1/<library>/series', (Request r, String library) => json({'series': [series]}));
  app.post('/v1/series/create', (Request r) async {
    Map b = await body(r);
    if (b['locked'] is! List || b.values.contains(null)) {
      return error(422, 'locked: must be present');
    }
    return json({'series': 2});
  });
  app.put('/v1/series/update', (Request r) async {
    Map b = await body(r);
    if (b['series'] is! int || b['locked'] is! List || b.values.contains(null)) {
      return error(422, 'series: required');
    }
    return json({'series': b['series']});
  });
  app.delete('/v1/series/delete', (Request r) => json({}));

  // library
  app.get('/v1/library', (Request r) => json({'library': [{'id': 1, 'name': 'Books', 'path': 'lib'}]}));
  app.post('/v1/library/create', (Request r) async {
    await body(r);
    return json({'library': 2});
  });
  app.put('/v1/library/update', (Request r) async {
    Map b = await body(r);
    return json({'library': b['library']});
  });
  app.delete('/v1/library/delete', (Request r) => json({}));
  app.put('/v1/library/scan', (Request r) => json({'jobId': jobId, 'status': 'waiting'}, 202));
  app.put('/v1/library/metadata', (Request r) => json({'jobId': jobId, 'status': 'running'}));
  app.put('/v1/scan', (Request r) => json({'jobId': jobId, 'status': 'waiting'}, 202));
  app.put('/v1/renewMetadata', (Request r) => json({'jobId': jobId, 'status': 'waiting'}, 202));
  app.get('/v1/folder', (Request r) => json({'child': ['lib', 'manga']}));
  app.put('/v1/folder', (Request r) =>
      r.url.queryParameters['path'] == null ? error(422, 'path: required') : json({}));

  // processing
  app.get('/v1/tasks', (Request r) => json({'tasks': [task()]}));
  app.get('/v1/tasks/<task>', (Request r, String id) =>
      id == jobId ? json({'task': task('completed')..['book'] = 1}) : error(404, 'Not found'));
  app.post('/v1/tasks/<task>/retry', (Request r, String id) => error(409, 'task: is completed, only failed tasks can be retried'));
  app.get('/v1/review', (Request r) => json({
    'reviews': [{
      ...task('needs_review'),
      'result': {'reason': 'metadata', 'candidates': [{'name': 'Frankenstein'}]},
      'reason': 'metadata',
      'options': null,
      'hints': {'name': 'pg84'},
      'user': 1
    }]
  }));
  app.post('/v1/review/<task>', (Request r, String id) async {
    Map b = await body(r);
    return json({'task': task(b['action'] == 'reject' ? 'failed' : 'waiting')});
  });

  // settings
  Map<String, dynamic> settings = {
    'url': 'https://kuebiko.example.org',
    'scan_interval': 900,
    'smtp': {'host': 'mail.example.org', 'port': 587, 'username': 'kuebiko', 'password': '********', 'encryption': 'STARTTLS', 'from_address': null, 'from_name': null},
    'anilist_token': null,
    'google_books_key': '********',
    'provider_order': ['anilist', 'google_books', 'openlibrary'],
    'match_threshold': 0.85,
    'metadata_review': true,
    'keep_original': true,
    'conversion_ttl': 604800
  };
  app.get('/v1/settings', (Request r) => json({'settings': settings}));
  app.post('/v1/settings', (Request r) async {
    Map b = await body(r);
    return json({'settings': {...settings, ...b}});
  });

  return app;
}
