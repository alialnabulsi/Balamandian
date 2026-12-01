import 'package:flutter/material.dart';

import '../../core/themes/startup_tokens.dart';

/// Semantic map colors; UI surfaces and controls continue to use ColorScheme.
abstract final class CampusMapTokens {
  static String _hex(Color color) =>
      '#${(color.toARGB32() & 0xffffff).toRadixString(16).padLeft(6, '0')}';
  static final route = _hex(StartupTokens.blue);
  static final destination = _hex(StartupTokens.navy);
  static final selection = _hex(StartupTokens.yellow);
  static final start = _hex(StartupTokens.green);
  static const casing = '#FFFFFF';
  static const building = '#D5CBBE';
  static const buildingSelection = '#63A4A9';
  static const simulation = '#9866BB';
  static const woodland = '#73886D';
  static const sportsSurface = '#8DA481';
  static const runningTrack = '#C7A394';
  static const pavedSurface = '#A49D92';
  static const walkway = '#AA9D8F';
  static const gate = '#857159';
  static const stoneSteps = '#AA9984';
  static const roadDay = '#DED6C9';
  static const roadNight = '#58504A';
  static const greenspaceDay = '#BAC7A9';
  static const greenspaceNight = '#414F40';
}
