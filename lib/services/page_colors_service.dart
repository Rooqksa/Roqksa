import 'package:cloud_firestore/cloud_firestore.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../widgets/roqksa_palette.dart';

class PageColors {
  const PageColors([this.data = const {}]);

  static const labels = {
    'background': 'خلفية الصفحة',
    'panel': 'البطاقات والقوائم',
    'text': 'لون النص',
    'accent': 'الأزرار والأيقونات',
    'chrome': 'كروم التطبيق · الشريط العلوي والسفلي',
  };

  final Map<String, dynamic> data;

  static Map<String, Color> colors(RoqksaPalette palette) => {
        'background': palette.background,
        'panel': palette.panel,
        'text': palette.ink,
        'accent': palette.accent,
        'chrome': palette.chrome,
      };

  RoqksaPalette palette([String? page]) {
    final defaults = colors(RoqksaPalette.studio);
    final pages = data['pages'];
    final sources = [data['global'], if (pages is Map) pages[page]];
    for (final source in sources) {
      if (source is! Map) continue;
      for (final key in labels.keys) {
        final value = source[key];
        if (value is int && value >= 0 && value <= 0xffffff) {
          defaults[key] = Color(0xff000000 | value);
        }
      }
    }
    return RoqksaPalette(
      RoqksaPalette.studio.label,
      defaults['background']!,
      defaults['panel']!,
      defaults['accent']!,
      text: defaults['text'],
      chromeColor: defaults['chrome'],
    );
  }

  static DocumentReference<Map<String, dynamic>> get _document =>
      FirebaseFirestore.instance.doc('appConfig/pageColors');

  static Stream<PageColors> watch() =>
      _document.snapshots().map((doc) => PageColors(doc.data() ?? const {}));

  static Future<void> save(String? page, Map<String, Color>? palette) =>
      FirebaseFirestore.instance.runTransaction((transaction) async {
        final snapshot = await transaction.get(_document);
        final data = snapshot.data() ?? <String, dynamic>{};
        final values = palette
            ?.map((key, color) => MapEntry(key, color.toARGB32() & 0xffffff));
        if (page == null) {
          data['global'] = values ?? <String, int>{};
          data['pages'] = <String, dynamic>{};
        } else {
          final pages = Map<String, dynamic>.from(data['pages'] as Map? ?? {});
          if (values == null) {
            pages.remove(page);
          } else {
            pages[page] = values;
          }
          data['pages'] = pages;
        }
        transaction.set(_document, data);
      });
}
