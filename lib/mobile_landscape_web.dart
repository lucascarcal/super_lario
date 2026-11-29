import 'dart:js_interop';

@JS('lockGameLandscape')
external JSPromise<JSAny?> _lockGameLandscape();

Future<void> requestLandscape() async {
  await _lockGameLandscape().toDart;
}
