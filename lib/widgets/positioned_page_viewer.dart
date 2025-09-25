import 'package:flutter/material.dart';

import 'package:pdf_contents_extractor/models/page_content.dart';
import 'package:pdf_contents_extractor/widgets/positioned_content_renderer.dart';

class PositionedPageViewer extends StatelessWidget {
  const PositionedPageViewer({
    super.key,
    required this.contentItems,
    this.pageSize,
  });

  final List<PageContentItem> contentItems;
  final Size? pageSize;

  static const double _scale = 2.0;

  @override
  Widget build(BuildContext context) {
    final computedSize = pageSize ?? _inferPageSize(contentItems);
    final pageJson = _toPageJson(contentItems, computedSize);
    final double effectiveMaxWidth = computedSize.width * _scale;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.grey.shade200,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Text(
              'Scale 2.0',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.only(bottom: 24),
            child: Center(
              child: PositionedContentRenderer(
                pageJson: pageJson,
                maxWidth: effectiveMaxWidth,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Size _inferPageSize(List<PageContentItem> items) {
    double maxX = 0;
    double maxY = 0;

    for (final item in items) {
      if (item.bbox.length >= 4) {
        final right = (item.bbox[2] as num).toDouble();
        final bottom = (item.bbox[3] as num).toDouble();
        if (right > maxX) {
          maxX = right;
        }
        if (bottom > maxY) {
          maxY = bottom;
        }
      }
    }

    final double width = maxX > 100 ? maxX : 595.0;
    final double height = maxY > 100 ? maxY : 842.0;
    return Size(width, height);
  }

  Map<String, dynamic> _toPageJson(List<PageContentItem> items, Size size) {
    return {
      'page_size': {
        'width': size.width,
        'height': size.height,
      },
      'content': [
        for (final item in items)
          {
            'type': item.type,
            'contents': item.contents,
            'bbox': item.bbox,
            'metadata': item.metadata,
          }
      ],
    };
  }
}
