import 'dart:ui' show ImageFilter;

import 'package:flutter/widgets.dart';

Widget applyCallPreviewEffect(Widget child, String effect) {
  return switch (effect) {
    'softBlur' => ImageFiltered(
        imageFilter: ImageFilter.blur(sigmaX: 4, sigmaY: 4),
        child: child,
      ),
    'grayscale' => ColorFiltered(
        colorFilter: const ColorFilter.matrix(<double>[
          .2126,
          .7152,
          .0722,
          0,
          0,
          .2126,
          .7152,
          .0722,
          0,
          0,
          .2126,
          .7152,
          .0722,
          0,
          0,
          0,
          0,
          0,
          1,
          0,
        ]),
        child: child,
      ),
    _ => child,
  };
}
