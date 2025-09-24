import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../models/contents_entry.dart';
import '../models/page_content.dart';

class ApiService {
  static const String baseUrl = 'http://localhost:8000';
  
  Future<TableOfContentsResponse> uploadPdf(File file) async {
    try {
      var request = http.MultipartRequest(
        'POST',
        Uri.parse('$baseUrl/upload'),
      );
      
      request.files.add(
        await http.MultipartFile.fromPath('file', file.path),
      );
      
      var streamedResponse = await request.send();
      var response = await http.Response.fromStream(streamedResponse);
      
      if (response.statusCode == 200) {
        final json = jsonDecode(response.body);
        return TableOfContentsResponse.fromJson(json);
      } else {
        throw Exception('업로드 실패: ${response.statusCode}');
      }
    } catch (e) {
      throw Exception('업로드 오류: $e');
    }
  }
  
  
  Future<bool> cleanupFile(String fileId) async {
    try {
      final response = await http.delete(
        Uri.parse('$baseUrl/cleanup/$fileId'),
      );
      
      return response.statusCode == 200;
    } catch (e) {
      print('파일 정리 오류: $e');
      return false;
    }
  }
  
  Future<bool> checkHealth() async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/health'),
      );
      
      return response.statusCode == 200;
    } catch (e) {
      return false;
    }
  }




  /// 페이지 상세 분석 (개별 문자/벡터/이미지 위치 정보 포함)
  Future<PageContentAnalysisResponse> analyzePageDetailedContent(int pageNumber, String fileId) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/analyze-page-detailed'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'page_number': pageNumber,
          'file_id': fileId,
        }),
      );
      
      if (response.statusCode == 200) {
        final json = jsonDecode(response.body);
        return PageContentAnalysisResponse.fromJson(json);
      } else {
        throw Exception('상세 페이지 분석 실패: ${response.statusCode}');
      }
    } catch (e) {
      throw Exception('상세 페이지 분석 오류: $e');
    }
  }
}