import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

import '../../features/chat/models/chat_models.dart';
import '../constants/app_constants.dart';
import 'api_client.dart';
import 'local_storage_service.dart';

class ChatService {
  final ApiClient _api = ApiClient.instance;
  final http.Client _client = http.Client();
  final LocalStorageService _storage = LocalStorageService.instance;

  Future<List<ChatConversation>> fetchConversations() async {
    final response = await _api.getJson('/api/v1/chat/conversations');
    final data = response['data'];
    final rawItems = data is Map<String, dynamic>
        ? data['conversations']
        : data;
    final items = rawItems is List<dynamic> ? rawItems : const <dynamic>[];
    return items
        .whereType<Map<String, dynamic>>()
        .map(ChatConversation.fromJson)
        .toList();
  }

  Future<ChatConversation> createConversation({
    required String title,
    String agentType = 'general',
  }) async {
    final response = await _api.postJson(
      '/api/v1/chat/conversations',
      body: <String, dynamic>{'title': title, 'agent_type': agentType},
    );
    return ChatConversation.fromJson(response['data'] as Map<String, dynamic>);
  }

  Future<List<ChatMessage>> fetchMessages(int conversationId) async {
    final response = await _api.getJson(
      '/api/v1/chat/conversations/$conversationId/messages',
    );
    final data = response['data'];
    final items = data is List<dynamic> ? data : const <dynamic>[];
    return items
        .whereType<Map<String, dynamic>>()
        .map(ChatMessage.fromJson)
        .toList();
  }

  Future<void> deleteConversation(int conversationId) async {
    await _api.deleteJson('/api/v1/chat/conversations/$conversationId');
  }

  Future<ChatUploadFile> uploadFile({required String filePath}) async {
    final response = await _api.postMultipartJson(
      '/api/v1/chat/upload',
      filePath: filePath,
      fieldName: 'file',
      contentType: _contentTypeForPath(filePath),
    );
    return ChatUploadFile.fromJson(response['data'] as Map<String, dynamic>);
  }

  Stream<ChatStreamEvent> streamChat({
    required int conversationId,
    required String content,
    String agentType = 'general',
    List<String> fileUrls = const <String>[],
    List<String> fileNames = const <String>[],
  }) async* {
    final token = _storage.getString(AppConstants.accessTokenKey);
    if (token == null || token.isEmpty) {
      throw ApiException('登录已过期，请重新登录');
    }

    final uri =
        Uri.parse(
          '${AppConstants.apiBaseUrl}/api/v1/chat/conversations/$conversationId/stream',
        ).replace(
          queryParameters: <String, String>{
            'content': content,
            'token': token,
            'agent_type': agentType,
            if (fileUrls.isNotEmpty) 'file_url': fileUrls.first,
            if (fileUrls.isNotEmpty) 'file_urls': fileUrls.join(','),
            if (fileNames.isNotEmpty) 'file_names': fileNames.join(','),
          },
        );

    final request = http.Request('GET', uri)
      ..headers['Accept'] = 'text/event-stream';
    final response = await _client.send(request);
    if (response.statusCode >= 400) {
      final body = await response.stream.bytesToString();
      throw ApiException(
        body.isEmpty ? '连接对话服务失败' : body,
        statusCode: response.statusCode,
      );
    }

    var eventName = 'message';
    final dataLines = <String>[];

    Future<ChatStreamEvent?> flush() async {
      if (dataLines.isEmpty) {
        eventName = 'message';
        return null;
      }
      final rawData = dataLines.join('\n');
      dataLines.clear();
      final event = eventName;
      eventName = 'message';
      if (rawData.trim().isEmpty) {
        return null;
      }
      try {
        final decoded = jsonDecode(rawData);
        if (decoded is Map<String, dynamic>) {
          return ChatStreamEvent(event: event, data: decoded);
        }
        return ChatStreamEvent(
          event: event,
          data: <String, dynamic>{'content': '$decoded'},
        );
      } catch (_) {
        return ChatStreamEvent(
          event: event,
          data: <String, dynamic>{'content': rawData},
        );
      }
    }

    await for (final line
        in response.stream
            .transform(utf8.decoder)
            .transform(const LineSplitter())) {
      if (line.isEmpty) {
        final event = await flush();
        if (event != null) {
          yield event;
        }
        continue;
      }
      if (line.startsWith('event:')) {
        eventName = line.substring(6).trim();
      } else if (line.startsWith('data:')) {
        dataLines.add(line.substring(5).trimLeft());
      }
    }

    final event = await flush();
    if (event != null) {
      yield event;
    }
  }

  MediaType _contentTypeForPath(String filePath) {
    final extension = filePath.split('.').last.toLowerCase();
    switch (extension) {
      case 'pdf':
        return MediaType('application', 'pdf');
      case 'doc':
        return MediaType('application', 'msword');
      case 'docx':
        return MediaType(
          'application',
          'vnd.openxmlformats-officedocument.wordprocessingml.document',
        );
      case 'txt':
        return MediaType('text', 'plain');
      case 'md':
        return MediaType('text', 'markdown');
      case 'png':
        return MediaType('image', 'png');
      case 'jpg':
      case 'jpeg':
        return MediaType('image', 'jpeg');
      case 'webp':
        return MediaType('image', 'webp');
      case 'wav':
        return MediaType('audio', 'wav');
      case 'mp3':
        return MediaType('audio', 'mpeg');
      case 'm4a':
        return MediaType('audio', 'm4a');
      case 'aac':
        return MediaType('audio', 'aac');
      case 'flac':
        return MediaType('audio', 'flac');
      case 'ogg':
        return MediaType('audio', 'ogg');
      case 'opus':
        return MediaType('audio', 'opus');
      case 'webm':
        return MediaType('video', 'webm');
      case 'mp4':
        return MediaType('video', 'mp4');
      case 'mov':
        return MediaType('video', 'quicktime');
      case 'avi':
        return MediaType('video', 'x-msvideo');
      case 'mkv':
        return MediaType('video', 'x-matroska');
      case 'wmv':
        return MediaType('video', 'x-ms-wmv');
      case 'flv':
        return MediaType('video', 'x-flv');
      case 'mpeg':
      case 'mpg':
        return MediaType('video', 'mpeg');
      default:
        return MediaType('application', 'octet-stream');
    }
  }
}
