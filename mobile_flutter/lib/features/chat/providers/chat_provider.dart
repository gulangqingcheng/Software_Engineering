import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/services/chat_service.dart';
import '../models/chat_models.dart';

class ChatProvider extends ChangeNotifier {
  final ChatService _chatService = ChatService();

  bool _isLoading = false;
  bool _isSending = false;
  bool _isUploading = false;
  String? _errorMessage;
  List<ChatConversation> _conversations = const <ChatConversation>[];
  List<ChatMessage> _messages = const <ChatMessage>[];
  List<PendingChatFile> _pendingFiles = const <PendingChatFile>[];
  int? _currentConversationId;
  String _activeAgentType = 'general';
  int? _boundUserId;
  int _bindRevision = 0;

  bool get isLoading => _isLoading;
  bool get isSending => _isSending;
  bool get isUploading => _isUploading;
  String? get errorMessage => _errorMessage;
  List<ChatConversation> get conversations => _conversations;
  List<ChatMessage> get messages => _messages;
  List<PendingChatFile> get pendingFiles => _pendingFiles;
  int? get currentConversationId => _currentConversationId;
  String get activeAgentType => _activeAgentType;

  ChatConversation? get currentConversation {
    for (final conversation in _conversations) {
      if (conversation.id == _currentConversationId) {
        return conversation;
      }
    }
    return null;
  }

  void bindUser(int? userId) {
    if (_boundUserId == userId) {
      return;
    }
    _boundUserId = userId;
    _bindRevision++;
    _isLoading = false;
    _isSending = false;
    _isUploading = false;
    _errorMessage = null;
    _conversations = const <ChatConversation>[];
    _messages = const <ChatMessage>[];
    _pendingFiles = const <PendingChatFile>[];
    _currentConversationId = null;
    _activeAgentType = 'general';
    scheduleMicrotask(notifyListeners);
  }

  Future<void> loadConversations() async {
    final revision = _bindRevision;
    _setLoading(true);
    try {
      final conversations = await _chatService.fetchConversations();
      if (_isStale(revision)) {
        return;
      }
      _conversations = conversations;
      _errorMessage = null;
      notifyListeners();
    } catch (error) {
      if (_isStale(revision)) {
        return;
      }
      _errorMessage = _friendlyError(error);
      notifyListeners();
    } finally {
      if (!_isStale(revision)) {
        _setLoading(false);
      }
    }
  }

  Future<void> switchConversation(int conversationId) async {
    final revision = _bindRevision;
    _setLoading(true);
    try {
      _currentConversationId = conversationId;
      final messages = await _chatService.fetchMessages(conversationId);
      if (_isStale(revision)) {
        return;
      }
      _messages = messages;
      _activeAgentType = currentConversation?.agentType ?? 'general';
      _errorMessage = null;
      notifyListeners();
    } catch (error) {
      if (_isStale(revision)) {
        return;
      }
      _errorMessage = _friendlyError(error);
      notifyListeners();
    } finally {
      if (!_isStale(revision)) {
        _setLoading(false);
      }
    }
  }

  void startNewConversation() {
    _currentConversationId = null;
    _messages = const <ChatMessage>[];
    _pendingFiles = const <PendingChatFile>[];
    _activeAgentType = 'general';
    _errorMessage = null;
    notifyListeners();
  }

  Future<void> deleteConversation(int conversationId) async {
    try {
      await _chatService.deleteConversation(conversationId);
      _conversations = _conversations
          .where((conversation) => conversation.id != conversationId)
          .toList();
      if (_currentConversationId == conversationId) {
        startNewConversation();
      } else {
        notifyListeners();
      }
    } catch (error) {
      _errorMessage = _friendlyError(error);
      notifyListeners();
    }
  }

  void useFeatureTag(String agentType) {
    _activeAgentType = _activeAgentType == agentType ? 'general' : agentType;
    notifyListeners();
  }

  Future<void> uploadPendingFile({
    required String filePath,
    required String fileName,
  }) async {
    if (_isUploading) {
      return;
    }
    final revision = _bindRevision;
    _isUploading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final uploaded = await _chatService.uploadFile(filePath: filePath);
      if (_isStale(revision)) {
        return;
      }
      _pendingFiles = <PendingChatFile>[
        ..._pendingFiles,
        PendingChatFile(
          fileUrl: uploaded.fileUrl,
          fileName: uploaded.fileName.isEmpty ? fileName : uploaded.fileName,
          localPath: filePath,
        ),
      ];
    } catch (error) {
      if (_isStale(revision)) {
        return;
      }
      _errorMessage = _friendlyError(error);
    } finally {
      if (!_isStale(revision)) {
        _isUploading = false;
        notifyListeners();
      }
    }
  }

  void removePendingFile(int index) {
    if (index < 0 || index >= _pendingFiles.length) {
      return;
    }
    _pendingFiles = <PendingChatFile>[
      ..._pendingFiles.take(index),
      ..._pendingFiles.skip(index + 1),
    ];
    notifyListeners();
  }

  Future<void> sendMessage(String content) async {
    final trimmed = content.trim();
    if ((trimmed.isEmpty && _pendingFiles.isEmpty) || _isSending) {
      return;
    }

    _isSending = true;
    _errorMessage = null;
    notifyListeners();

    final revision = _bindRevision;
    var conversationId = _currentConversationId;
    try {
      if (conversationId == null) {
        final conversation = await _chatService.createConversation(
          title: _defaultTitle(_activeAgentType),
          agentType: _activeAgentType,
        );
        if (_isStale(revision)) {
          return;
        }
        _conversations = <ChatConversation>[conversation, ..._conversations];
        _currentConversationId = conversation.id;
        conversationId = conversation.id;
      }

      final now = DateTime.now();
      final files = _pendingFiles;
      final effectiveContent = trimmed.isEmpty ? '分析上传的文件' : trimmed;
      final userMessage = ChatMessage(
        id: 'local-user-${now.microsecondsSinceEpoch}',
        conversationId: conversationId,
        role: 'user',
        content: files.isEmpty
            ? effectiveContent
            : '$effectiveContent\n${files.map((file) => '附件：${file.fileName}').join('\n')}',
        messageType: files.isEmpty ? 'text' : 'file',
        createdAt: now,
        status: ChatMessageStatus.sent,
      );
      final assistantMessage = ChatMessage(
        id: 'local-ai-${now.microsecondsSinceEpoch}',
        conversationId: conversationId,
        role: 'assistant',
        content: '',
        messageType: 'text',
        createdAt: now,
        agentName: _agentDisplayName(_activeAgentType),
        status: ChatMessageStatus.sent,
        streaming: true,
        isThinking: _activeAgentType == 'general',
      );
      _messages = <ChatMessage>[..._messages, userMessage, assistantMessage];
      _pendingFiles = const <PendingChatFile>[];
      _touchConversation(conversationId, effectiveContent);
      notifyListeners();

      await for (final event in _chatService.streamChat(
        conversationId: conversationId,
        content: effectiveContent,
        agentType: _activeAgentType,
        fileUrls: files.map((file) => file.fileUrl).toList(),
        fileNames: files.map((file) => file.fileName).toList(),
      )) {
        if (_isStale(revision)) {
          return;
        }
        if (event.event == 'done') {
          _updateLastAssistant(streaming: false, isThinking: false);
          continue;
        }
        if (event.event == 'error') {
          final message = event.data['error'] as String? ?? '对话连接中断，请稍后重试';
          _updateLastAssistant(
            appendContent: '\n\n[$message]',
            streaming: false,
            isThinking: false,
          );
          _errorMessage = message;
          continue;
        }

        final type = event.data['type'] as String?;
        if (type == 'thinking') {
          _updateLastAssistant(
            appendThinking: event.data['content'] as String? ?? '',
            isThinking: true,
          );
        } else if (type == 'status') {
          final agentName = event.data['agent_name'] as String?;
          final message = event.data['message'] as String?;
          _updateLastAssistant(
            agentName: agentName,
            appendThinking: message == null ? null : '$message\n',
            isThinking: true,
          );
        } else {
          _updateLastAssistant(
            appendContent: event.data['content'] as String? ?? '',
            agentName: event.data['agent_name'] as String?,
            isThinking: false,
          );
        }
      }
      if (_isStale(revision)) {
        return;
      }
      _updateLastAssistant(streaming: false, isThinking: false);
      await loadConversations();
    } catch (error) {
      if (_isStale(revision)) {
        return;
      }
      _errorMessage = _friendlyError(error);
      _updateLastAssistant(
        appendContent: '\n\n[发送失败：$_errorMessage]',
        status: ChatMessageStatus.error,
        streaming: false,
        isThinking: false,
      );
    } finally {
      if (!_isStale(revision)) {
        _isSending = false;
        notifyListeners();
      }
    }
  }

  void _updateLastAssistant({
    String? appendContent,
    String? appendThinking,
    String? agentName,
    ChatMessageStatus? status,
    bool? streaming,
    bool? isThinking,
  }) {
    if (_messages.isEmpty) {
      return;
    }
    final index = _messages.lastIndexWhere((message) => !message.isUser);
    if (index < 0) {
      return;
    }
    final current = _messages[index];
    final updated = current.copyWith(
      content: '${current.content}${appendContent ?? ''}',
      thinking: '${current.thinking}${appendThinking ?? ''}',
      agentName: agentName,
      status: status,
      streaming: streaming,
      isThinking: isThinking,
    );
    _messages = <ChatMessage>[
      ..._messages.take(index),
      updated,
      ..._messages.skip(index + 1),
    ];
    notifyListeners();
  }

  void _touchConversation(int conversationId, String content) {
    _conversations = _conversations.map((conversation) {
      if (conversation.id != conversationId) {
        return conversation;
      }
      final shouldRename =
          conversation.title.isEmpty || conversation.title == '新对话';
      return conversation.copyWith(
        title: shouldRename ? _deriveTitle(content) : conversation.title,
        lastMessage: content,
        messageCount: conversation.messageCount + 1,
        updatedAt: DateTime.now(),
      );
    }).toList();
  }

  void _setLoading(bool value) {
    _isLoading = value;
    notifyListeners();
  }

  bool _isStale(int revision) => revision != _bindRevision;

  String _friendlyError(Object error) {
    final text = error.toString();
    return text.replaceFirst('Exception: ', '');
  }
}

String _defaultTitle(String agentType) {
  return switch (agentType) {
    'resume' => '简历评估',
    'recording' => '录音分析',
    'question' => '面试题生成',
    _ => '新对话',
  };
}

String _agentDisplayName(String agentType) {
  return switch (agentType) {
    'resume' => '简历评估',
    'recording' => '录音分析',
    'question' => '题目生成',
    'multi' => 'multi',
    _ => '通用面试助手',
  };
}

String _deriveTitle(String content) {
  final cleaned = content
      .replaceAll(RegExp(r'[#>*_`~\[\]（）(){}|!-]'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  if (cleaned.isEmpty) {
    return '新对话';
  }
  return cleaned.length > 24 ? '${cleaned.substring(0, 24)}...' : cleaned;
}
