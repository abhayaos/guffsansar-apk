import 'package:material_ui/material_ui.dart';

/// Minimal inline-bold parser for the backend's `**bold**` convention.
///
/// Splits on `**` and emphasises the odd segments — enough for confession
/// bodies without pulling a markdown package into the app.
TextSpan boldText(String text, TextStyle base) {
  final parts = text.split('**');
  final spans = <TextSpan>[];
  for (var i = 0; i < parts.length; i++) {
    if (parts[i].isEmpty) continue;
    spans.add(
      TextSpan(
        text: parts[i],
        style: i.isOdd
            // Keep the base color (theme-adaptive); only add weight. Forcing
            // Colors.white made `**bold**` invisible on light backgrounds.
            ? base.copyWith(fontWeight: FontWeight.w700)
            : base,
      ),
    );
  }
  if (spans.isEmpty) spans.add(TextSpan(text: text, style: base));
  return TextSpan(children: spans);
}
