class ChatConversation {
  const ChatConversation({
    required this.id,
    required this.title,
    required this.agentType,
    required this.messageCount,
    this.lastMessage,
    this.createdAt,
    this.updatedAt,
  });

  final int id;
  final String title;
  final String agentType;
  final int messageCount;
  final String? lastMessage;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  factory ChatConversation.fromJson(Map<String, dynamic> json) {
    return ChatConversation(
      id: (json['id'] as num).toInt(),
      title: json['title'] as String? ?? '新对话',
      agentType: json['agent_type'] as String? ?? 'general',
      messageCount: (json['message_count'] as num?)?.toInt() ?? 0,
      lastMessage: json['last_message'] as String?,
      createdAt: _parseDate(json['created_at']),
      updatedAt: _parseDate(json['updated_at']),
    );
  }

  ChatConversation copyWith({
    String? title,
    String? lastMessage,
    int? messageCount,
    DateTime? updatedAt,
  }) {
    return ChatConversation(
      id: id,
      title: title ?? this.title,
      agentType: agentType,
      messageCount: messageCount ?? this.messageCount,
      lastMessage: lastMessage ?? this.lastMessage,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.conversationId,
    required this.role,
    required this.content,
    required this.messageType,
    required this.createdAt,
    this.agentName,
    this.fileName,
    this.fileUrl,
    this.status = ChatMessageStatus.sent,
    this.streaming = false,
    this.thinking = '',
    this.isThinking = false,
  });

  final String id;
  final int conversationId;
  final String role;
  final String content;
  final String messageType;
  final DateTime createdAt;
  final String? agentName;
  final String? fileName;
  final String? fileUrl;
  final ChatMessageStatus status;
  final bool streaming;
  final String thinking;
  final bool isThinking;

  bool get isUser => role == 'user';

  factory ChatMessage.fromJson(Map<String, dynamic> json) {
    return ChatMessage(
      id: '${json['id']}',
      conversationId: (json['conversation_id'] as num).toInt(),
      role: json['role'] as String? ?? 'assistant',
      content: json['content'] as String? ?? '',
      messageType: json['message_type'] as String? ?? 'text',
      createdAt: _parseDate(json['created_at']) ?? DateTime.now(),
      agentName: json['agent_name'] as String?,
      fileName: json['file_name'] as String?,
      fileUrl: json['file_url'] as String?,
    );
  }

  ChatMessage copyWith({
    String? id,
    String? content,
    String? agentName,
    ChatMessageStatus? status,
    bool? streaming,
    String? thinking,
    bool? isThinking,
  }) {
    return ChatMessage(
      id: id ?? this.id,
      conversationId: conversationId,
      role: role,
      content: content ?? this.content,
      messageType: messageType,
      createdAt: createdAt,
      agentName: agentName ?? this.agentName,
      fileName: fileName,
      fileUrl: fileUrl,
      status: status ?? this.status,
      streaming: streaming ?? this.streaming,
      thinking: thinking ?? this.thinking,
      isThinking: isThinking ?? this.isThinking,
    );
  }
}

enum ChatMessageStatus { sending, sent, error }

class ChatStreamEvent {
  const ChatStreamEvent({required this.event, required this.data});

  final String event;
  final Map<String, dynamic> data;
}

class ChatUploadFile {
  const ChatUploadFile({required this.fileUrl, required this.fileName});

  final String fileUrl;
  final String fileName;

  factory ChatUploadFile.fromJson(Map<String, dynamic> json) {
    return ChatUploadFile(
      fileUrl: json['file_url'] as String? ?? '',
      fileName: json['file_name'] as String? ?? '已上传文件',
    );
  }
}

class PendingChatFile {
  const PendingChatFile({
    required this.fileUrl,
    required this.fileName,
    required this.localPath,
  });

  final String fileUrl;
  final String fileName;
  final String localPath;
}

DateTime? _parseDate(dynamic value) {
  if (value is! String || value.isEmpty) {
    return null;
  }
  return DateTime.tryParse(value);
}
