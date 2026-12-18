/// Installing the web app on the device (PWA). Only does anything on the web;
/// see the `window.pwa` script in web/index.html.
library;

export 'pwa_stub.dart' if (dart.library.js_interop) 'pwa_web.dart';
