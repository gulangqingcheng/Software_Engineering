import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../features/auth/providers/auth_provider.dart';
import '../../../features/chat/screens/chat_screen.dart';
import '../../../features/chat/providers/chat_provider.dart';
import '../../../features/interview/providers/interview_provider.dart';
import '../../../features/interview/screens/interview_setup_tab.dart';
import '../../../features/profile/screens/profile_screen.dart';
import '../../../features/question_bank/screens/question_bank_screen.dart';
import '../../../shared/widgets/app_bottom_nav.dart';

class MainShellScreen extends StatefulWidget {
  const MainShellScreen({super.key, this.initialIndex = 1});

  final int initialIndex;

  @override
  State<MainShellScreen> createState() => _MainShellScreenState();
}

class _MainShellScreenState extends State<MainShellScreen> {
  late int _currentIndex;
  bool _chatHistoryOpen = false;
  int? _boundUserId;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final userId = context.watch<AuthProvider>().user?.id;
    if (_boundUserId == userId) {
      return;
    }
    _boundUserId = userId;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }

      final chat = context.read<ChatProvider>();
      final interview = context.read<InterviewProvider>();
      chat.bindUser(userId);
      interview.bindUser(userId);

      if (userId != null) {
        chat.loadConversations();
        interview.loadHistory();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final panelWidth = MediaQuery.of(context).size.width * 0.72;
    final pages = <Widget>[
      ChatScreen(
        onToggleHistory: () {
          setState(() {
            _chatHistoryOpen = !_chatHistoryOpen;
          });
        },
        onCloseHistory: () {
          setState(() {
            _chatHistoryOpen = false;
          });
        },
      ),
      const InterviewSetupTabScreen(showAppBar: false),
      const QuestionBankScreen(),
      const ProfileScreen(embedded: true),
    ];

    return Scaffold(
      body: Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          AnimatedPositioned(
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutCubic,
            left: _chatHistoryOpen ? panelWidth : 0,
            right: _chatHistoryOpen ? -panelWidth : 0,
            top: 0,
            bottom: 0,
            child: Column(
              children: <Widget>[
                Expanded(
                  child: IndexedStack(index: _currentIndex, children: pages),
                ),
                AppBottomNav(
                  currentIndex: _currentIndex,
                  onTap: (index) {
                    setState(() {
                      _currentIndex = index;
                      _chatHistoryOpen = false;
                    });
                  },
                ),
              ],
            ),
          ),
          if (_chatHistoryOpen)
            Positioned(
              left: panelWidth,
              right: 0,
              top: 0,
              bottom: 0,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  setState(() {
                    _chatHistoryOpen = false;
                  });
                },
                child: const SizedBox.expand(),
              ),
            ),
          AnimatedPositioned(
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutCubic,
            left: _chatHistoryOpen ? 0 : -panelWidth,
            top: 0,
            bottom: 0,
            width: panelWidth,
            child: ChatHistoryPanel(
              onClose: () {
                setState(() {
                  _chatHistoryOpen = false;
                });
              },
            ),
          ),
        ],
      ),
    );
  }
}
