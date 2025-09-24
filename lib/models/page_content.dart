class PageContentItem {
  final String type; // "text", "svg", "png", "path"
  final dynamic contents;
  final List<double> bbox; // [x0, y0, x1, y1]
  final Map<String, dynamic> metadata;

  PageContentItem({
    required this.type,
    required this.contents,
    required this.bbox,
    required this.metadata,
  });

  factory PageContentItem.fromJson(Map<String, dynamic> json) {
    return PageContentItem(
      type: json['type'] as String,
      contents: json['contents'],
      bbox: (json['bbox'] as List<dynamic>)
          .map((e) => (e as num).toDouble())
          .toList(),
      metadata: json['metadata'] as Map<String, dynamic>,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'type': type,
      'contents': contents,
      'bbox': bbox,
      'metadata': metadata,
    };
  }

  bool get isText => type == 'text';
  bool get isSvg => type == 'svg';
  bool get isPng => type == 'png';
  bool get isPath => type == 'path';

  // LaTeX 텍스트인지 확인
  bool get isLatex =>
      isText &&
      contents is String &&
      (contents as String).contains(RegExp(r'[_^{}]'));

  // 텍스트 메타데이터 접근자
  String? get fontName => metadata['font_name'];
  double? get fontSize => metadata['font_size']?.toDouble();
  bool get isSubscript => metadata['is_subscript'] == true;
  bool get isSuperscript => metadata['is_superscript'] == true;
  int? get textColor => metadata['color'];
  double get textRotation => (metadata['rotation'] as num?)?.toDouble() ?? 0.0;

  // 벡터 메타데이터 접근자
  double? get strokeWidth => metadata['stroke_width']?.toDouble();
  String? get strokeColor => metadata['stroke_color'];
  String? get fillColor => metadata['fill_color'];

  // 이미지 메타데이터 접근자
  String? get imageFormat => metadata['format'];
  double? get imageWidth => metadata['width']?.toDouble();
  double? get imageHeight => metadata['height']?.toDouble();
  double? get imageRotation => metadata['rotation']?.toDouble();
  int? get imageXref => metadata['xref'];

  // 위치 정보 접근자
  double get x => bbox[0];
  double get y => bbox[1];
  double get width => (bbox[2] - bbox[0]);
  double get height => (bbox[3] - bbox[1]);
}

class PageContentAnalysisResponse {
  final bool success;
  final String message;
  final int page;
  final List<PageContentItem> content;

  PageContentAnalysisResponse({
    required this.success,
    required this.message,
    required this.page,
    required this.content,
  });

  factory PageContentAnalysisResponse.fromJson(Map<String, dynamic> json) {
    return PageContentAnalysisResponse(
      success: json['success'] as bool,
      message: json['message'] as String,
      page: (json['page'] as num).toInt(),
      content: (json['content'] as List<dynamic>)
          .map((e) => PageContentItem.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'success': success,
      'message': message,
      'page': page,
      'content': content.map((e) => e.toJson()).toList(),
    };
  }
}
