import 'package:flutter/material.dart';

import '../../../domain/models/guide_models.dart';
import 'guide_markdown_body.dart';
import 'guide_sources.dart';

class GuideArticleReading extends StatelessWidget {
  const GuideArticleReading({
    super.key,
    required this.article,
    required this.onLink,
  });

  final GuideArticle article;
  final ValueChanged<String?> onLink;

  static final _sourcesHeading = RegExp(
    r'^#{1,6} +(Official sources|المصادر الرسمية) *$',
    caseSensitive: false,
    multiLine: true,
  );
  static final _sourceEntry = RegExp(
    r'^[-*] +\[([^\]]+)\]\(([^\s)]+)\)(?:\s+[–—-]\s+(.+))?$',
  );

  @override
  Widget build(BuildContext context) {
    var body = article.markdown.trim();
    final lines = body.split('\n');
    if (lines.first.trim() == '# ${article.summary.title}') {
      body = lines.skip(1).join('\n').trimLeft();
    }
    final opening = body.split(RegExp(r'\r?\n\s*\r?\n')).first.trim();
    if (opening.isNotEmpty && opening == article.summary.summary.trim()) {
      body = body.substring(body.indexOf(opening) + opening.length).trimLeft();
    }

    var extra = '';
    final heading = _sourcesHeading.allMatches(body).lastOrNull;
    if (heading != null &&
        !RegExp(
          r'^#{1,6} ',
          multiLine: true,
        ).hasMatch(body.substring(heading.end))) {
      final attribution = body.substring(heading.end).trim();
      extra = attribution
          .split('\n')
          .where((line) {
            final match = _sourceEntry.firstMatch(line.trim());
            if (match == null) return true;
            return !article.sources.any(
              (source) =>
                  source.label.trim() == match[1] &&
                  source.url == match[2] &&
                  (source.locator?.trim() ?? '') == (match[3]?.trim() ?? ''),
            );
          })
          .join('\n')
          .trim();
      body = body.substring(0, heading.start).trimRight();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (body.isNotEmpty) GuideMarkdownBody(markdown: body, onLink: onLink),
        if (article.sources.isNotEmpty || extra.isNotEmpty) ...[
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Divider(),
          ),
          GuideSources(
            sources: article.sources,
            onOpen: onLink,
            additionalAttribution: extra.isEmpty
                ? null
                : GuideMarkdownBody(markdown: extra, onLink: onLink),
          ),
        ],
      ],
    );
  }
}
