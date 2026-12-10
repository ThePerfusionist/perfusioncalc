// Mobile/desktop implementation of the PDF "download".
// Opens a system save dialog (Android: Storage Access Framework,
// iOS: Files app). The user chooses the location and optionally the
// filename, then file_picker writes the PDF there.
//
// Advantages over a share sheet:
//   - Clear "save" behavior, no confusion with sharing
//   - Works without storage permissions on Android 10+
//   - Same UX on Android and iOS

import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';

Future<void> downloadPdf(Uint8List bytes, String filename) async {
  // saveFile() opens the system save dialog.
  // - bytes: the PDF as a Uint8List is written directly (mobile)
  // - fileName: suggested filename (the user can edit it); always ends in
  //   .pdf (pdf_export.dart)
  // - mimeType: 'application/pdf'. On Android the SAF document type is
  //   derived from the .pdf extension of fileName anyway; the parameter
  //   states the type for the platforms that use it.
  // - dialogTitle: dialog header
  // - saveExtensions: PDF filter of the desktop save dialogs
  //
  // Return value: Uri of the saved file, or null (user cancelled).
  // We don't use it further, so it's ignored.
  // FilePicker.saveFile(), not FilePicker.platform.saveFile(): v11.0.0 moved
  // the class to static methods and removed the instance-based access via
  // .platform. v13: `type` was dropped (it never had an effect in
  // saveFile()) and `allowedExtensions` became `saveExtensions` in the
  // per-platform options; both old parameters are deprecated and go away in
  // v14. Signature checked against the v13.6.1 source.
  await FilePicker.saveFile(
    dialogTitle: 'Save PDF',
    fileName: filename,
    bytes: bytes,
    mimeType: 'application/pdf',
    darwinOptions: const DarwinOptions(saveExtensions: ['pdf']),
    windowsOptions: const WindowsOptions(saveExtensions: ['pdf']),
    linuxOptions: const LinuxOptions(saveExtensions: ['pdf']),
  );
}
