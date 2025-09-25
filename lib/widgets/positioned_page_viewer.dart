import 'package:flutter/material.dart';

import 'package:pdf_contents_extractor/models/page_content.dart';
import 'package:pdf_contents_extractor/widgets/positioned_content_renderer.dart';

/// Renders a single PDF page using absolute positioning at a configurable scale.
class PositionedPageViewer extends StatefulWidget {
  const PositionedPageViewer({
    super.key,
    required this.contentItems,
    this.pageSize,
  });

  final List<PageContentItem> contentItems;
  final Size? pageSize;

  @override
  State<PositionedPageViewer> createState() => _PositionedPageViewerState();
}

class _PositionedPageViewerState extends State<PositionedPageViewer> {
  static const double _minScale = 0.5;
  static const double _maxScale = 3.0;
  static const double _scaleStep = 0.1;

  double _scaleFactor = 2.0;

  @override
  Widget build(BuildContext context) {
    final computedSize = widget.pageSize ?? _inferPageSize(widget.contentItems);
    final pageJson = _toPageJson(widget.contentItems, computedSize);
    final double effectiveMaxWidth = computedSize.width * _scaleFactor;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildScaleControls(),
        const SizedBox(height: 8),
        Expanded(
          child: Center(
            child: ClipRect(
              child: SizedBox(
                width: effectiveMaxWidth,
                child: PositionedContentRenderer(
                  pageJson: pageJson,
                  maxWidth: effectiveMaxWidth,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// Builds the zoom slider displayed above the page preview.
  Widget _buildScaleControls() {
    return Material(
      elevation: 1,
      color: Colors.grey.shade100,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          children: [
            const Icon(Icons.zoom_out_map, size: 18),
            const SizedBox(width: 8),
            Expanded(
              child: Slider(
                min: _minScale,
                max: _maxScale,
                divisions: ((_maxScale - _minScale) / _scaleStep).round(),
                label: _scaleFactor.toStringAsFixed(2),
                value: _scaleFactor,
                onChanged: (value) {
                  setState(() {
                    _scaleFactor = double.parse(value.toStringAsFixed(2));
                  });
                },
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '${_scaleFactor.toStringAsFixed(2)}x',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }

  /// Estimates the original PDF page size from the analysed items.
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

  /// Builds the JSON payload expected by [PositionedContentRenderer].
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
