import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'marketplace_image_access.dart';
import 'marketplace_tokens.dart';

class MarketplaceImage extends StatefulWidget {
  const MarketplaceImage({
    super.key,
    required this.url,
    required this.slug,
    required this.label,
    this.aspectRatio = MarketplaceTokens.imageAspect,
  });
  final String? url;
  final String slug, label;
  final double aspectRatio;
  @override
  State<MarketplaceImage> createState() => _MarketplaceImageState();
}

class _MarketplaceImageState extends State<MarketplaceImage> {
  String? _replacement;
  bool _attempted = false;

  @override
  void didUpdateWidget(covariant MarketplaceImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url) {
      _replacement = null;
      _attempted = false;
    }
  }

  Widget _fallback(BuildContext context, Object error, StackTrace? stack) {
    final refresh = MarketplaceImageAccess.maybeOf(context);
    final original = widget.url;
    if (!_attempted &&
        refresh != null &&
        original != null &&
        error is NetworkImageLoadException &&
        error.statusCode == 410) {
      _attempted = true;
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted || widget.url != original) return;
        try {
          final replacement = await refresh.refreshImage(original);
          if (mounted && widget.url == original && replacement != null) {
            setState(() => _replacement = replacement);
          }
        } catch (_) {
          // Keep the existing placeholder when the image was withdrawn.
        }
      });
    }
    return MarketplaceLocalImage(slug: widget.slug);
  }

  @override
  Widget build(BuildContext context) => Semantics(
    image: true,
    label: widget.label,
    excludeSemantics: true,
    child: AspectRatio(
      aspectRatio: widget.aspectRatio,
      child: widget.url == null
          ? MarketplaceLocalImage(slug: widget.slug)
          : Image.network(
              _replacement ?? widget.url!,
              fit: BoxFit.cover,
              errorBuilder: _fallback,
              loadingBuilder: (context, child, progress) => progress == null
                  ? child
                  : Stack(
                      fit: StackFit.expand,
                      children: [
                        MarketplaceLocalImage(slug: widget.slug),
                        const Center(
                          child: CircularProgressIndicator(
                            semanticsLabel: 'Loading place image',
                          ),
                        ),
                      ],
                    ),
            ),
    ),
  );
}

class MarketplaceLocalImage extends StatelessWidget {
  const MarketplaceLocalImage({super.key, required this.slug});
  final String slug;
  @override
  Widget build(BuildContext context) {
    final asset = MarketplaceTokens.placeholder(slug);
    if (asset.endsWith('.svg')) {
      return SvgPicture.asset(
        asset,
        fit: BoxFit.cover,
        excludeFromSemantics: true,
      );
    }
    return Image.asset(
      asset,
      fit: BoxFit.cover,
      excludeFromSemantics: true,
      frameBuilder: (context, child, frame, synchronous) =>
          frame != null || synchronous
          ? child
          : SvgPicture.asset(
              '${MarketplaceTokens.imageRoot}/generic.svg',
              fit: BoxFit.cover,
              excludeFromSemantics: true,
            ),
      errorBuilder: (context, error, stack) => SvgPicture.asset(
        '${MarketplaceTokens.imageRoot}/generic.svg',
        fit: BoxFit.cover,
        excludeFromSemantics: true,
      ),
    );
  }
}
