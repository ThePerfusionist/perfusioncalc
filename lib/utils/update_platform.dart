// What the update check needs from the platform it runs on (v0.4.56).
// Web and native differ completely, so each has its own file; the conditional
// import is the same pattern as pdf_download_web/_stub.

import 'update_platform_io.dart'
    if (dart.library.js_interop) 'update_platform_web.dart' as impl;

abstract class UpdatePlatform {
  /// The newest published version, such as "0.4.57". Throws without an
  /// answer, or with one that does not come from the expected address.
  Future<String> fetchLatestVersion();

  /// Completes with true as soon as [version] can be started.
  Future<bool> prepare(String version);

  /// Starts the new version. All entered values are lost.
  void reload();

  /// Called when the connection comes back. Only the web can tell.
  void Function()? onOnline;
}

UpdatePlatform createUpdatePlatform() => impl.createUpdatePlatform();

/// Not defaultTargetPlatform: that one also says Android in a widget test and
/// in a browser on a phone.
bool get runsOnAndroid => impl.runsOnAndroid;
