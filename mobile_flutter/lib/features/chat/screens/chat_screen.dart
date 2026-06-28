import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:provider/provider.dart';

import '../../../features/auth/providers/auth_provider.dart';
import '../../../shared/widgets/mobile_design.dart';
import '../models/chat_models.dart';
import '../providers/chat_provider.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({
    super.key,
    required this.onToggleHistory,
    required this.onCloseHistory,
  });

  final VoidCallback onToggleHistory;
  final VoidCallback onCloseHistory;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  bool _loaded = false;
  int? _loadedUserId;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final userId = context.watch<AuthProvider>().user?.id;
    if (_loaded && _loadedUserId == userId) {
      return;
    }
    _loaded = true;
    _loadedUserId = userId;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      final chat = context.read<ChatProvider>();
      chat.bindUser(userId);
      if (userId != null) {
        chat.loadConversations();
      }
    });
  }

  void _startNewConversation() {
    context.read<ChatProvider>().startNewConversation();
    widget.onCloseHistory();
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('已新建对话')));
  }

  @override
  Widget build(BuildContext context) {
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    return ColoredBox(
      color: MobileColors.pageBg,
      child: SafeArea(
        child: Column(
          children: <Widget>[
            _ChatTopBar(
              onMenuTap: widget.onToggleHistory,
              onNewTap: _startNewConversation,
            ),
            const Expanded(child: _ChatBody()),
            if (!keyboardOpen) const _QuickActionBar(),
            const _MessageInputBar(),
          ],
        ),
      ),
    );
  }
}

class _ChatTopBar extends StatelessWidget {
  const _ChatTopBar({required this.onMenuTap, required this.onNewTap});

  final VoidCallback onMenuTap;
  final VoidCallback onNewTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 6, 18, 12),
      child: SizedBox(
        height: 44,
        child: Stack(
          children: <Widget>[
            Align(
              alignment: Alignment.centerLeft,
              child: IconButton(
                icon: const Icon(
                  Icons.menu_rounded,
                  color: MobileColors.text,
                  size: 27,
                ),
                onPressed: onMenuTap,
              ),
            ),
            const Center(
              child: Text(
                '智能对话',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: MobileColors.text,
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: Container(
                width: 42,
                height: 42,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: MobileColors.primaryGradient,
                  boxShadow: <BoxShadow>[
                    BoxShadow(
                      color: Color(0x263F73F6),
                      blurRadius: 14,
                      offset: Offset(0, 7),
                    ),
                  ],
                ),
                child: IconButton(
                  padding: EdgeInsets.zero,
                  icon: const Icon(
                    Icons.add_rounded,
                    color: Colors.white,
                    size: 26,
                  ),
                  onPressed: onNewTap,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ChatBody extends StatelessWidget {
  const _ChatBody();

  @override
  Widget build(BuildContext context) {
    return Consumer<ChatProvider>(
      builder: (context, chat, _) {
        if (chat.isLoading && chat.messages.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }
        if (chat.messages.isEmpty) {
          return const _EmptyChatBody();
        }
        return _MessageList(messages: chat.messages);
      },
    );
  }
}

class _EmptyChatBody extends StatelessWidget {
  const _EmptyChatBody();

  @override
  Widget build(BuildContext context) {
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[Color(0xFFF7FBFF), Color(0xFFF2F7FF)],
        ),
      ),
      child: Stack(
        children: <Widget>[
          Positioned(
            right: -80,
            top: 90,
            child: _SoftCircle(size: 210, color: Color(0xFFEAF1FF)),
          ),
          const Positioned(left: 42, top: 84, child: _DotPattern()),
          const Positioned(right: 54, bottom: 120, child: _DotPattern()),
          LayoutBuilder(
            builder: (context, constraints) {
              final imageWidth =
                  MediaQuery.of(context).size.width *
                  (keyboardOpen ? 0.36 : 0.48);
              return SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(28, keyboardOpen ? 8 : 20, 28, 16),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Image.asset(
                          'assets/images/中间主插画_白底.png',
                          width: imageWidth,
                          fit: BoxFit.contain,
                        ),
                        SizedBox(height: keyboardOpen ? 12 : 18),
                        Text(
                          '开始一个新的对话吧',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: MobileColors.primary,
                            fontSize: keyboardOpen ? 19 : 21,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        if (!keyboardOpen) ...const <Widget>[
                          SizedBox(height: 10),
                          Text(
                            '我可以帮你解答面试相关问题、评估简历、\n分析录音或生成面试题目',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: MobileColors.textMuted,
                              fontSize: 14,
                              height: 1.55,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _SoftCircle extends StatelessWidget {
  const _SoftCircle({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color.withValues(alpha: 0.72),
      ),
    );
  }
}

class _DotPattern extends StatelessWidget {
  const _DotPattern();

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: 0.45,
      child: SizedBox(
        width: 82,
        child: Wrap(
          spacing: 9,
          runSpacing: 9,
          children: List<Widget>.generate(
            30,
            (_) => Container(
              width: 4,
              height: 4,
              decoration: const BoxDecoration(
                color: Color(0xFFBFD3FF),
                shape: BoxShape.circle,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MessageList extends StatefulWidget {
  const _MessageList({required this.messages});

  final List<ChatMessage> messages;

  @override
  State<_MessageList> createState() => _MessageListState();
}

class _MessageListState extends State<_MessageList> {
  final ScrollController _scrollController = ScrollController();

  @override
  void didUpdateWidget(covariant _MessageList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.messages != widget.messages) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    if (!_scrollController.hasClients) {
      return;
    }
    _scrollController.animateTo(
      _scrollController.position.maxScrollExtent,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
      itemCount: widget.messages.length,
      itemBuilder: (context, index) {
        final message = widget.messages[index];
        if (message.isUser) {
          return _UserBubble(message: message);
        }
        return _AiBubble(message: message);
      },
    );
  }
}

class _AiBubble extends StatelessWidget {
  const _AiBubble({required this.message});

  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final body = message.content.isEmpty && message.streaming
        ? '正在思考...'
        : message.content;
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const CircleAvatar(
            radius: 19,
            backgroundColor: MobileColors.primary,
            child: Icon(
              Icons.smart_toy_outlined,
              color: Colors.white,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                if (message.agentName != null) ...<Widget>[
                  Text(
                    message.agentName!,
                    style: const TextStyle(
                      color: MobileColors.textMuted,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                ],
                if (message.thinking.isNotEmpty && message.isThinking)
                  Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEFF5FF),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      message.thinking,
                      style: const TextStyle(
                        color: MobileColors.textMuted,
                        fontSize: 13,
                        height: 1.45,
                      ),
                    ),
                  ),
                Container(
                  padding: const EdgeInsets.all(17),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    boxShadow: const <BoxShadow>[
                      BoxShadow(
                        color: Color(0x0D2C4A7A),
                        blurRadius: 18,
                        offset: Offset(0, 8),
                      ),
                    ],
                  ),
                  child: MarkdownBody(
                    data: body,
                    selectable: true,
                    styleSheet: MarkdownStyleSheet(
                      p: TextStyle(
                        color: message.status == ChatMessageStatus.error
                            ? const Color(0xFFE11D48)
                            : MobileColors.text,
                        fontSize: 16,
                        height: 1.55,
                      ),
                      strong: const TextStyle(fontWeight: FontWeight.w800),
                      em: const TextStyle(fontStyle: FontStyle.italic),
                      h1: const TextStyle(
                        color: MobileColors.text,
                        fontSize: 20,
                        height: 1.35,
                        fontWeight: FontWeight.w900,
                      ),
                      h2: const TextStyle(
                        color: MobileColors.text,
                        fontSize: 18,
                        height: 1.4,
                        fontWeight: FontWeight.w900,
                      ),
                      h3: const TextStyle(
                        color: MobileColors.text,
                        fontSize: 17,
                        height: 1.45,
                        fontWeight: FontWeight.w800,
                      ),
                      listBullet: const TextStyle(
                        color: MobileColors.text,
                        fontSize: 16,
                        height: 1.55,
                      ),
                      code: const TextStyle(
                        color: Color(0xFF23405F),
                        backgroundColor: Color(0xFFEFF5FF),
                        fontSize: 14,
                        height: 1.45,
                      ),
                      codeblockDecoration: BoxDecoration(
                        color: const Color(0xFFF2F6FC),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: MobileColors.border),
                      ),
                      blockquote: const TextStyle(
                        color: MobileColors.textMuted,
                        fontSize: 15,
                        height: 1.5,
                      ),
                      blockquoteDecoration: const BoxDecoration(
                        color: Color(0xFFF6F9FE),
                        border: Border(
                          left: BorderSide(
                            color: MobileColors.primary,
                            width: 3,
                          ),
                        ),
                      ),
                      blockSpacing: 8,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      _formatTime(message.createdAt),
                      style: const TextStyle(color: MobileColors.textMuted),
                    ),
                    if (message.streaming) ...<Widget>[
                      const SizedBox(width: 8),
                      const SizedBox(
                        width: 12,
                        height: 12,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _UserBubble extends StatelessWidget {
  const _UserBubble({required this.message});

  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: <Widget>[
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 15,
                  ),
                  decoration: BoxDecoration(
                    gradient: MobileColors.primaryGradient,
                    borderRadius: BorderRadius.circular(18),
                    boxShadow: const <BoxShadow>[
                      BoxShadow(
                        color: Color(0x263F73F6),
                        blurRadius: 16,
                        offset: Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Text(
                    message.content,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      height: 1.4,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              const CircleAvatar(
                radius: 18,
                backgroundColor: Color(0xFFE8F0FF),
                child: Icon(Icons.person, color: MobileColors.primary),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '${_formatTime(message.createdAt)}  ✓✓',
            style: const TextStyle(color: MobileColors.textMuted),
          ),
        ],
      ),
    );
  }
}

class _QuickActionBar extends StatelessWidget {
  const _QuickActionBar();

  @override
  Widget build(BuildContext context) {
    final active = context.select<ChatProvider, String>(
      (provider) => provider.activeAgentType,
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: Row(
        children: <Widget>[
          Expanded(
            child: _QuickActionChip(
              icon: Icons.description_outlined,
              label: '简历分析',
              color: MobileColors.primary,
              active: active == 'resume',
              onTap: () => context.read<ChatProvider>().useFeatureTag('resume'),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _QuickActionChip(
              icon: Icons.mic_none_rounded,
              label: '录音分析',
              color: Color(0xFF14B8A6),
              active: active == 'recording',
              onTap: () =>
                  context.read<ChatProvider>().useFeatureTag('recording'),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _QuickActionChip(
              icon: Icons.edit_note_rounded,
              label: '面试题生成',
              color: Color(0xFF8B5CF6),
              active: active == 'question',
              onTap: () =>
                  context.read<ChatProvider>().useFeatureTag('question'),
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickActionChip extends StatelessWidget {
  const _QuickActionChip({
    required this.icon,
    required this.label,
    required this.color,
    required this.active,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(22),
      onTap: onTap,
      child: Container(
        height: 38,
        decoration: BoxDecoration(
          color: active
              ? color.withValues(alpha: 0.1)
              : Colors.white.withValues(alpha: 0.88),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: active ? color : MobileColors.border),
          boxShadow: const <BoxShadow>[
            BoxShadow(
              color: Color(0x0D2C4A7A),
              blurRadius: 14,
              offset: Offset(0, 6),
            ),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Icon(icon, color: color, size: 16),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: color,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MessageInputBar extends StatefulWidget {
  const _MessageInputBar();

  @override
  State<_MessageInputBar> createState() => _MessageInputBarState();
}

class _MessageInputBarState extends State<_MessageInputBar> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _controller.text;
    final chat = context.read<ChatProvider>();
    final hasFile = chat.pendingFiles.isNotEmpty;
    if (text.trim().isEmpty && !hasFile) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('请输入问题或先选择文件')));
      return;
    }
    _controller.clear();
    await chat.sendMessage(text);
    if (!mounted) {
      return;
    }
    final error = chat.errorMessage;
    if (error != null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error)));
    }
  }

  Future<void> _pickFile() async {
    FilePickerResult? result;
    try {
      result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: <String>[
          'pdf',
          'doc',
          'docx',
          'txt',
          'md',
          'png',
          'jpg',
          'jpeg',
          'webp',
          'mp3',
          'wav',
          'm4a',
          'aac',
          'flac',
          'ogg',
          'opus',
          'webm',
          'mp4',
          'mov',
          'avi',
          'mkv',
          'wmv',
          'flv',
          'mpeg',
          'mpg',
        ],
      );
    } catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('文件选择失败：$error')));
      return;
    }
    if (!mounted || result == null || result.files.isEmpty) {
      return;
    }
    final file = result.files.single;
    final path = file.path;
    if (file.size > _maxChatUploadBytes) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('文件不能超过 100MB')));
      return;
    }
    if (path == null || path.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('无法读取所选文件')));
      return;
    }
    await context.read<ChatProvider>().uploadPendingFile(
      filePath: path,
      fileName: file.name,
    );
    if (!mounted) {
      return;
    }
    final error = context.read<ChatProvider>().errorMessage;
    if (error != null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error)));
    } else {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('已添加附件：${file.name}')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final isSending = context.select<ChatProvider, bool>(
      (provider) => provider.isSending,
    );
    final isUploading = context.select<ChatProvider, bool>(
      (provider) => provider.isUploading,
    );
    final pendingFiles = context.select<ChatProvider, List<PendingChatFile>>(
      (provider) => provider.pendingFiles,
    );
    return SafeArea(
      top: false,
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 2),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (pendingFiles.isNotEmpty) _PendingFileBar(files: pendingFiles),
            Container(
              height: 54,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.96),
                borderRadius: BorderRadius.circular(27),
                border: Border.all(color: MobileColors.border),
                boxShadow: const <BoxShadow>[
                  BoxShadow(
                    color: Color(0x142B5B96),
                    blurRadius: 18,
                    offset: Offset(0, 8),
                  ),
                ],
              ),
              child: Row(
                children: <Widget>[
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      border: Border.all(color: MobileColors.border),
                    ),
                    child: IconButton(
                      padding: EdgeInsets.zero,
                      icon: isUploading
                          ? const SizedBox(
                              width: 17,
                              height: 17,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(
                              Icons.add_rounded,
                              color: MobileColors.primary,
                              size: 23,
                            ),
                      onPressed: isSending || isUploading ? null : _pickFile,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      maxLines: 1,
                      minLines: 1,
                      enabled: !isSending,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _send(),
                      decoration: const InputDecoration(
                        hintText: '输入您的问题...',
                        hintStyle: TextStyle(
                          color: Color(0xFFA1A9BA),
                          fontSize: 14,
                        ),
                        border: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        isDense: true,
                        contentPadding: EdgeInsets.symmetric(vertical: 8),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    width: 42,
                    height: 42,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: MobileColors.primaryGradient,
                      boxShadow: <BoxShadow>[
                        BoxShadow(
                          color: Color(0x263F73F6),
                          blurRadius: 14,
                          offset: Offset(0, 7),
                        ),
                      ],
                    ),
                    child: IconButton(
                      icon: isSending
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2.4,
                              ),
                            )
                          : const Icon(
                              Icons.send_rounded,
                              color: Colors.white,
                              size: 20,
                            ),
                      onPressed: isSending ? null : _send,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

const int _maxChatUploadBytes = 100 * 1024 * 1024;

class _PendingFileBar extends StatelessWidget {
  const _PendingFileBar({required this.files});

  final List<PendingChatFile> files;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 36,
      child: ListView.separated(
        padding: const EdgeInsets.only(bottom: 8),
        scrollDirection: Axis.horizontal,
        itemBuilder: (context, index) {
          final file = files[index];
          return Container(
            padding: const EdgeInsets.only(left: 10, right: 4),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: MobileColors.border),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const Icon(
                  Icons.attach_file_rounded,
                  color: MobileColors.primary,
                  size: 16,
                ),
                const SizedBox(width: 4),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 160),
                  child: Text(
                    file.fileName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: MobileColors.text,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(
                    Icons.close_rounded,
                    color: MobileColors.textMuted,
                    size: 16,
                  ),
                  onPressed: () =>
                      context.read<ChatProvider>().removePendingFile(index),
                ),
              ],
            ),
          );
        },
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemCount: files.length,
      ),
    );
  }
}

class ChatHistoryPanel extends StatelessWidget {
  const ChatHistoryPanel({super.key, required this.onClose});

  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: SafeArea(
        child: Container(
          decoration: const BoxDecoration(
            color: Color(0xF7FFFFFF),
            borderRadius: BorderRadius.only(
              topRight: Radius.circular(26),
              bottomRight: Radius.circular(26),
            ),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: Color(0x1A2B5B96),
                blurRadius: 28,
                offset: Offset(8, 0),
              ),
            ],
          ),
          child: Column(
            children: <Widget>[
              const SizedBox(height: 14),
              Container(
                width: 46,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFD9E2F2),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 22, 14, 12),
                child: Row(
                  children: <Widget>[
                    const Icon(
                      Icons.history_rounded,
                      color: MobileColors.text,
                      size: 22,
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        '对话历史',
                        style: TextStyle(
                          color: MobileColors.text,
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(
                        Icons.keyboard_double_arrow_left_rounded,
                        color: MobileColors.textMuted,
                      ),
                      onPressed: onClose,
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Consumer<ChatProvider>(
                  builder: (context, chat, _) {
                    if (chat.isLoading && chat.conversations.isEmpty) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    if (chat.conversations.isEmpty) {
                      return const Center(
                        child: Text(
                          '暂无历史对话',
                          style: TextStyle(color: MobileColors.textMuted),
                        ),
                      );
                    }
                    return RefreshIndicator(
                      onRefresh: chat.loadConversations,
                      child: ListView.separated(
                        padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                        itemBuilder: (context, index) {
                          final conversation = chat.conversations[index];
                          return _HistoryItem(
                            conversation: conversation,
                            active:
                                conversation.id == chat.currentConversationId,
                            onTap: () async {
                              await chat.switchConversation(conversation.id);
                              onClose();
                            },
                            onDelete: () =>
                                chat.deleteConversation(conversation.id),
                          );
                        },
                        separatorBuilder: (_, _) => const SizedBox(height: 6),
                        itemCount: chat.conversations.length,
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HistoryItem extends StatelessWidget {
  const _HistoryItem({
    required this.conversation,
    required this.active,
    required this.onTap,
    required this.onDelete,
  });

  final ChatConversation conversation;
  final bool active;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: active ? const Color(0xFFEFF5FF) : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: active ? const Color(0xFFD4E2FF) : Colors.transparent,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    conversation.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: MobileColors.text,
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                SizedBox(
                  width: 28,
                  height: 28,
                  child: IconButton(
                    padding: EdgeInsets.zero,
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(
                      Icons.delete_outline_rounded,
                      color: MobileColors.textMuted,
                      size: 16,
                    ),
                    onPressed: onDelete,
                  ),
                ),
              ],
            ),
            if (conversation.lastMessage != null) ...<Widget>[
              const SizedBox(height: 2),
              Text(
                conversation.lastMessage!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: MobileColors.textMuted,
                  fontSize: 12,
                  height: 1.25,
                ),
              ),
            ],
            const SizedBox(height: 4),
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    '共 ${conversation.messageCount} 条',
                    style: const TextStyle(
                      color: MobileColors.textMuted,
                      fontSize: 11,
                    ),
                  ),
                ),
                Text(
                  _formatHistoryTime(
                    conversation.updatedAt ?? conversation.createdAt,
                  ),
                  style: const TextStyle(
                    color: MobileColors.textMuted,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

String _formatTime(DateTime value) {
  final local = value.toLocal();
  return '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
}

String _formatHistoryTime(DateTime? value) {
  if (value == null) {
    return '';
  }
  final local = value.toLocal();
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(local.year, local.month, local.day);
  final time =
      '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
  if (day == today) {
    return time;
  }
  if (day == today.subtract(const Duration(days: 1))) {
    return '昨天 $time';
  }
  if (now.year == local.year) {
    return '${local.month}/${local.day}';
  }
  return '${local.year}/${local.month}/${local.day}';
}
