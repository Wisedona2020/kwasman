import 'dart:html' as html;

// Web: a full page reload is the only reliable retry, because Firebase keeps
// its failed initialization state for the life of the isolate.
void reloadWebPage() {
  html.window.location.reload();
}
