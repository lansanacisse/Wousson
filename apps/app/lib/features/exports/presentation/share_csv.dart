import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:share_plus/share_plus.dart';

/// Sort un CSV de l'application (ADR-051).
///
/// SUR LE WEB, IL SE TÉLÉCHARGE. `share_plus` y ouvrirait d'abord la feuille
/// de partage du navigateur, et celle de Windows ne propose pas
/// d'enregistrer : le comptable sur PC n'aurait pas son fichier.
/// `XFile.saveTo` fait sur le Web un lien de téléchargement, typé
/// `text/csv` : `Printing.sharePdf`, utilisé avant, le typait en PDF.
///
/// Sur téléphone, la feuille de partage du système : enregistrer, WhatsApp,
/// courriel.
Future<void> shareCsv(Uint8List bytes, String fileName) async {
  final file = XFile.fromData(bytes, mimeType: 'text/csv', name: fileName);
  if (kIsWeb) {
    await file.saveTo(fileName);
    return;
  }
  await SharePlus.instance.share(
    ShareParams(files: <XFile>[file], fileNameOverrides: <String>[fileName]),
  );
}
