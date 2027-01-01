import 'package:web/web.dart' as web;

// Web: a full page reload is the only reliable retry, because Firebase keeps
// its failed initialization state for the life of the isolate.
void reloadWebPage() {
  web.window.location.reload();
}
