import 'dart:io';
import 'dart:convert';

import 'package:balamandian/data/services/campus_dataset_service.dart';

/// Measures host-side asset loading and parsing. It has no platform renderer.
void main(List<String> args) {
  final directory = args.single;
  final watch = Stopwatch()..start();
  final meta = File('$directory/campus.json').readAsStringSync();
  final files = [
    ...CampusDatasetService.files,
    if (CampusDatasetService.includesSiteFeatures(meta))
      CampusDatasetService.siteFeaturesFile,
  ];
  final data = {
    'campus': meta,
    for (final path in files)
      path: File('$directory/$path.geojson').readAsStringSync(),
  };
  final readUs = watch.elapsedMicroseconds;
  final initialRss = ProcessInfo.currentRss;
  final samples = <int>[];
  final service = CampusDatasetService();
  for (var i = 0; i < 15; i++) {
    watch
      ..reset()
      ..start();
    final parsed = service.parse(data);
    samples.add(watch.elapsedMicroseconds);
    if (parsed.destinations.isEmpty) {
      throw StateError('Missing campus catalog.');
    }
  }
  final cold = samples.removeAt(0);
  samples.sort();
  stdout.writeln(
    jsonEncode({
      'scope': 'Windows host Dart JIT process, excludes Mapbox and Android',
      'read_utf8_us': readUs,
      'first_parse_us': cold,
      'median_repeat_parse_us': samples[samples.length ~/ 2],
      'max_repeat_parse_us': samples.last,
      'rss_before_parsing_bytes': initialRss,
      'peak_process_rss_bytes': ProcessInfo.maxRss,
    }),
  );
}
