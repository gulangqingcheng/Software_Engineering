import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../app/app_router.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/services/api_client.dart';
import '../../../core/utils/formatters.dart';
import '../../../features/auth/providers/auth_provider.dart';
import '../../../features/interview/models/interview_models.dart';
import '../../../features/interview/providers/interview_provider.dart';
import '../../../shared/widgets/mobile_design.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.onOpenInterviewTab,
    required this.onOpenProfileTab,
  });

  final VoidCallback onOpenInterviewTab;
  final VoidCallback onOpenProfileTab;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final TextEditingController _positionController = TextEditingController(
    text: '前端开发工程师',
  );

  String _interviewType = 'technical';
  String _difficulty = 'medium';
  int _questionCount = 5;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<InterviewProvider>().loadRecentSessions();
    });
  }

  @override
  void dispose() {
    _positionController.dispose();
    super.dispose();
  }

  Future<void> _startInterview() async {
    final targetPosition = _positionController.text.trim();
    if (targetPosition.isEmpty) {
      _showMessage('请输入目标岗位');
      return;
    }

    final provider = context.read<InterviewProvider>();
    try {
      final detail = await provider.createAndStartSession(
        targetPosition: targetPosition,
        interviewType: _interviewType,
        difficulty: _difficulty,
        questionCount: _questionCount,
        answerMode: 'mixed',
        useProfile: true,
      );
      if (!mounted) {
        return;
      }
      Navigator.of(context).pushNamed(
        AppRouter.interviewRoom,
        arguments: InterviewRoomArgs(sessionId: detail.id),
      );
    } on ApiException catch (error) {
      _showMessage(error.message);
    } catch (_) {
      _showMessage('创建面试失败，请稍后重试');
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final interview = context.watch<InterviewProvider>();
    final sessions = interview.recentSessions;

    return Scaffold(
      backgroundColor: MobileColors.pageBg,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () =>
              context.read<InterviewProvider>().loadRecentSessions(),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 104),
            children: <Widget>[
              _BrandHeader(
                username: auth.user?.username ?? 'admin',
                onOpenProfile: widget.onOpenProfileTab,
              ),
              const SizedBox(height: 18),
              _InterviewHeroCard(
                positionController: _positionController,
                interviewType: _interviewType,
                difficulty: _difficulty,
                questionCount: _questionCount,
                isLoading: interview.isSubmitting,
                onTypeChanged: (value) =>
                    setState(() => _interviewType = value),
                onDifficultyChanged: (value) =>
                    setState(() => _difficulty = value),
                onQuestionCountChanged: (value) =>
                    setState(() => _questionCount = value),
                onStart: _startInterview,
              ),
              const SizedBox(height: 18),
              _RecentInterviewCard(sessions: sessions),
            ],
          ),
        ),
      ),
    );
  }
}

class _BrandHeader extends StatelessWidget {
  const _BrandHeader({required this.username, required this.onOpenProfile});

  final String username;
  final VoidCallback onOpenProfile;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Container(
          width: 60,
          height: 60,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: <Color>[Color(0xFF28D8C8), Color(0xFF03A6CF)],
            ),
            borderRadius: BorderRadius.circular(16),
          ),
          child: const Icon(
            Icons.smart_toy_outlined,
            color: Colors.white,
            size: 34,
          ),
        ),
        const SizedBox(width: 14),
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                '智能面试助手',
                style: TextStyle(
                  color: MobileColors.text,
                  fontSize: 23,
                  fontWeight: FontWeight.w900,
                ),
              ),
              SizedBox(height: 5),
              Text(
                'AI 助力，高效面试',
                style: TextStyle(color: MobileColors.textMuted, fontSize: 16),
              ),
            ],
          ),
        ),
        InkWell(
          onTap: onOpenProfile,
          borderRadius: BorderRadius.circular(24),
          child: Row(
            children: <Widget>[
              CircleAvatar(
                radius: 24,
                backgroundColor: MobileColors.primary,
                child: Text(
                  username.isEmpty
                      ? 'A'
                      : username.characters.first.toUpperCase(),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                username,
                style: const TextStyle(
                  color: MobileColors.text,
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const Icon(Icons.keyboard_arrow_down, color: MobileColors.text),
            ],
          ),
        ),
      ],
    );
  }
}

class _InterviewHeroCard extends StatelessWidget {
  const _InterviewHeroCard({
    required this.positionController,
    required this.interviewType,
    required this.difficulty,
    required this.questionCount,
    required this.isLoading,
    required this.onTypeChanged,
    required this.onDifficultyChanged,
    required this.onQuestionCountChanged,
    required this.onStart,
  });

  final TextEditingController positionController;
  final String interviewType;
  final String difficulty;
  final int questionCount;
  final bool isLoading;
  final ValueChanged<String> onTypeChanged;
  final ValueChanged<String> onDifficultyChanged;
  final ValueChanged<int> onQuestionCountChanged;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    return AppSurfaceCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'AI 面试室 ✨',
                      style: TextStyle(
                        color: MobileColors.text,
                        fontSize: 31,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    SizedBox(height: 12),
                    Text(
                      '按岗位生成题目，支持文字和语音混合回答，结束后自动生成详细报告。',
                      style: TextStyle(
                        color: MobileColors.textMuted,
                        fontSize: 16,
                        height: 1.55,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              const SoftIconBox(
                icon: Icons.chat_bubble_outline,
                color: MobileColors.primary,
                size: 74,
                iconSize: 38,
              ),
            ],
          ),
          const SizedBox(height: 22),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border.all(color: MobileColors.border),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              children: <Widget>[
                _SettingRow(
                  icon: Icons.work_outline,
                  color: MobileColors.primary,
                  title: '目标岗位',
                  valueWidget: SizedBox(
                    width: 148,
                    child: TextField(
                      controller: positionController,
                      textAlign: TextAlign.right,
                      decoration: const InputDecoration(
                        isDense: true,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        contentPadding: EdgeInsets.zero,
                      ),
                      style: const TextStyle(
                        color: MobileColors.textMuted,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                _SettingRow(
                  icon: Icons.code_outlined,
                  color: MobileColors.green,
                  title: '面试类型',
                  valueWidget: _ValueDropdown(
                    value: interviewType,
                    label: AppFormatters.formatInterviewType(interviewType),
                    options: AppConstants.interviewTypeLabels,
                    onChanged: onTypeChanged,
                  ),
                ),
                _SettingRow(
                  icon: Icons.bar_chart_rounded,
                  color: MobileColors.orange,
                  title: '难度',
                  valueWidget: _ValueDropdown(
                    value: difficulty,
                    label: AppFormatters.formatDifficulty(difficulty),
                    options: AppConstants.difficultyLabels,
                    onChanged: onDifficultyChanged,
                    color: MobileColors.orange,
                  ),
                ),
                _SettingRow(
                  icon: Icons.description_outlined,
                  color: MobileColors.primary,
                  title: '题目数量',
                  showDivider: false,
                  valueWidget: _QuestionStepper(
                    value: questionCount,
                    onChanged: onQuestionCountChanged,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          GradientActionButton(
            label: '开始面试',
            icon: Icons.play_arrow_rounded,
            isLoading: isLoading,
            onTap: onStart,
          ),
          const SizedBox(height: 14),
          const Center(
            child: Text(
              '智能评分 · 详细报告 · 个性化反馈',
              style: TextStyle(color: MobileColors.textMuted, fontSize: 14),
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingRow extends StatelessWidget {
  const _SettingRow({
    required this.icon,
    required this.color,
    required this.title,
    required this.valueWidget,
    this.showDivider = true,
  });

  final IconData icon;
  final Color color;
  final String title;
  final Widget valueWidget;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        SizedBox(
          height: 70,
          child: Row(
            children: <Widget>[
              SoftIconBox(icon: icon, color: color),
              const SizedBox(width: 16),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    color: MobileColors.text,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              valueWidget,
              const SizedBox(width: 8),
              const Icon(Icons.chevron_right, color: MobileColors.textMuted),
            ],
          ),
        ),
        if (showDivider) const Divider(height: 1, color: MobileColors.border),
      ],
    );
  }
}

class _ValueDropdown extends StatelessWidget {
  const _ValueDropdown({
    required this.value,
    required this.label,
    required this.options,
    required this.onChanged,
    this.color = MobileColors.primary,
  });

  final String value;
  final String label;
  final Map<String, String> options;
  final ValueChanged<String> onChanged;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      initialValue: value,
      onSelected: onChanged,
      itemBuilder: (context) {
        return options.entries
            .map(
              (entry) => PopupMenuItem<String>(
                value: entry.key,
                child: Text(entry.value),
              ),
            )
            .toList();
      },
      child: SmallPill(label: label, color: color),
    );
  }
}

class _QuestionStepper extends StatelessWidget {
  const _QuestionStepper({required this.value, required this.onChanged});

  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 38,
      decoration: BoxDecoration(
        color: const Color(0xFFF7FAFF),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: MobileColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          _StepButton(
            icon: Icons.remove,
            onTap: value > 3 ? () => onChanged(value - 1) : null,
          ),
          Container(
            width: 48,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              border: Border.symmetric(
                vertical: BorderSide(color: MobileColors.border),
              ),
            ),
            child: Text(
              '$value',
              style: const TextStyle(
                color: MobileColors.text,
                fontSize: 17,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          _StepButton(
            icon: Icons.add,
            onTap: value < 10 ? () => onChanged(value + 1) : null,
          ),
        ],
      ),
    );
  }
}

class _StepButton extends StatelessWidget {
  const _StepButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: SizedBox(
        width: 38,
        height: 38,
        child: Icon(icon, color: MobileColors.textMuted, size: 20),
      ),
    );
  }
}

class _RecentInterviewCard extends StatelessWidget {
  const _RecentInterviewCard({required this.sessions});

  final List<InterviewSession> sessions;

  @override
  Widget build(BuildContext context) {
    final displaySessions = sessions.isEmpty
        ? _sampleSessions
        : sessions.take(3).toList();

    return AppSurfaceCard(
      child: Column(
        children: <Widget>[
          Row(
            children: <Widget>[
              const SoftIconBox(
                icon: Icons.access_time_filled,
                color: MobileColors.primary,
                size: 34,
                iconSize: 19,
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  '最近面试',
                  style: TextStyle(
                    color: MobileColors.text,
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              TextButton(
                onPressed: () =>
                    Navigator.of(context).pushNamed(AppRouter.interviewHistory),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text('查看全部'),
                    Icon(Icons.chevron_right, size: 18),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          for (var i = 0; i < displaySessions.length; i++) ...<Widget>[
            _RecentInterviewItem(
              session: displaySessions[i],
              color: _itemColors[i % _itemColors.length],
            ),
            if (i != displaySessions.length - 1) const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }
}

class _RecentInterviewItem extends StatelessWidget {
  const _RecentInterviewItem({required this.session, required this.color});

  final InterviewSession session;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final score = session.totalScore;
    final isFinished = score != null || session.status == 'finished';

    return InkWell(
      onTap: session.id <= 0
          ? null
          : () {
              Navigator.of(context).pushNamed(
                isFinished
                    ? AppRouter.interviewReport
                    : AppRouter.interviewRoom,
                arguments: isFinished
                    ? InterviewReportArgs(sessionId: session.id)
                    : InterviewRoomArgs(sessionId: session.id),
              );
            },
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: MobileColors.border),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: <Widget>[
            SoftIconBox(icon: Icons.code, color: color, size: 58, iconSize: 29),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    session.title.isNotEmpty
                        ? session.title
                        : '${session.targetPosition} AI 面试',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: MobileColors.text,
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${AppFormatters.formatInterviewType(session.interviewType)} · '
                    '${AppFormatters.formatDifficulty(session.difficulty)} · '
                    '${session.questionCount}题',
                    style: const TextStyle(
                      color: MobileColors.textMuted,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    AppFormatters.formatDateTime(session.createdAt),
                    style: const TextStyle(
                      color: MobileColors.textMuted,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                if (score != null)
                  Text.rich(
                    TextSpan(
                      children: <InlineSpan>[
                        TextSpan(
                          text: score.toStringAsFixed(1),
                          style: const TextStyle(
                            color: MobileColors.primary,
                            fontSize: 24,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const TextSpan(
                          text: '/100',
                          style: TextStyle(
                            color: MobileColors.textMuted,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  const SizedBox(height: 28),
                const SizedBox(height: 6),
                SmallPill(
                  label: isFinished ? '已结束' : '进行中',
                  color: MobileColors.green,
                ),
              ],
            ),
            const SizedBox(width: 6),
            const Icon(Icons.chevron_right, color: MobileColors.textMuted),
          ],
        ),
      ),
    );
  }
}

const _itemColors = <Color>[
  MobileColors.primary,
  MobileColors.green,
  MobileColors.orange,
];

final _sampleSessions = <InterviewSession>[
  InterviewSession(
    id: -1,
    userId: 0,
    title: '前端开发工程师 AI 面试',
    targetPosition: '前端开发工程师',
    interviewType: 'technical',
    difficulty: 'medium',
    questionCount: 5,
    answerMode: 'mixed',
    status: 'finished',
    totalScore: 36.5,
    createdAt: DateTime(2024, 5, 13, 14, 30),
  ),
  InterviewSession(
    id: -2,
    userId: 0,
    title: '前端开发工程师 AI 面试',
    targetPosition: '前端开发工程师',
    interviewType: 'technical',
    difficulty: 'medium',
    questionCount: 5,
    answerMode: 'mixed',
    status: 'finished',
    totalScore: 51.5,
    createdAt: DateTime(2024, 5, 12, 10, 15),
  ),
  InterviewSession(
    id: -3,
    userId: 0,
    title: '律师 AI 面试',
    targetPosition: '律师',
    interviewType: 'comprehensive',
    difficulty: 'easy',
    questionCount: 5,
    answerMode: 'mixed',
    status: 'finished',
    totalScore: 17,
    createdAt: DateTime(2024, 5, 10, 9, 20),
  ),
];
