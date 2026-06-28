import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../app/app_router.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/services/api_client.dart';
import '../../../core/utils/formatters.dart';
import '../models/interview_models.dart';
import '../providers/interview_provider.dart';
import 'interview_history_screen.dart';

class InterviewSetupTabScreen extends StatefulWidget {
  const InterviewSetupTabScreen({
    super.key,
    required this.showAppBar,
    this.initialInterviewType,
  });

  final bool showAppBar;
  final String? initialInterviewType;

  @override
  State<InterviewSetupTabScreen> createState() =>
      _InterviewSetupTabScreenState();
}

class _InterviewSetupTabScreenState extends State<InterviewSetupTabScreen> {
  final TextEditingController _positionController = TextEditingController();

  String _interviewType = 'technical';
  String _difficulty = 'medium';
  int _questionCount = 5;
  final String _answerMode = 'mixed';
  final bool _useProfile = true;

  @override
  void initState() {
    super.initState();
    _positionController.text = '前端开发工程师';

    final initialType = widget.initialInterviewType;
    if (initialType != null &&
        AppConstants.interviewTypeLabels.containsKey(initialType)) {
      _interviewType = initialType;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<InterviewProvider>().loadHistory();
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
        answerMode: _answerMode,
        useProfile: _useProfile,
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

  Future<void> _showPositionEditor() async {
    final controller = TextEditingController(text: _positionController.text);

    final value = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            bottom: MediaQuery.of(context).viewInsets.bottom + 20,
          ),
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const Text(
                  '目标岗位',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: _InterviewHomeStyle.text,
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: controller,
                  autofocus: true,
                  decoration: const InputDecoration(
                    hintText: '例如：前端开发工程师',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: FilledButton(
                    onPressed: () {
                      Navigator.of(context).pop(controller.text.trim());
                    },
                    child: const Text('确认'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );

    if (value != null && value.isNotEmpty) {
      setState(() {
        _positionController.text = value;
      });
    }
  }

  Future<void> _showOptionPicker({
    required String title,
    required String value,
    required List<_PickerOption> options,
    required ValueChanged<String> onChanged,
    bool showLeadingIcons = true,
  }) async {
    final selected = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Container(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFDCE6F5),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: _InterviewHomeStyle.text,
                  ),
                ),
                const SizedBox(height: 16),
                ...options.map((item) {
                  final active = item.value == value;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () {
                        Navigator.of(context).pop(item.value);
                      },
                      child: Container(
                        height: 54,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        decoration: BoxDecoration(
                          color: active
                              ? const Color(0xFFEFF5FF)
                              : const Color(0xFFF8FAFF),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: active
                                ? _InterviewHomeStyle.primary
                                : const Color(0xFFE6EDF7),
                          ),
                        ),
                        child: Row(
                          children: <Widget>[
                            if (showLeadingIcons) ...<Widget>[
                              Icon(
                                item.icon,
                                color: active
                                    ? _InterviewHomeStyle.primary
                                    : _InterviewHomeStyle.textMuted,
                              ),
                              const SizedBox(width: 12),
                            ],
                            Expanded(
                              child: Text(
                                item.label,
                                style: TextStyle(
                                  color: active
                                      ? _InterviewHomeStyle.primary
                                      : _InterviewHomeStyle.text,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            if (active)
                              const Icon(
                                Icons.check_circle_rounded,
                                color: _InterviewHomeStyle.primary,
                              ),
                          ],
                        ),
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),
        );
      },
    );

    if (selected != null) {
      onChanged(selected);
    }
  }

  @override
  Widget build(BuildContext context) {
    final interview = context.watch<InterviewProvider>();
    final recentSessions = interview.historySessions.take(3).toList();

    return Scaffold(
      appBar: widget.showAppBar ? AppBar(title: const Text('面试')) : null,
      backgroundColor: _InterviewHomeStyle.pageBg,
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[
              Color(0xFFEAF5FF),
              Color(0xFFF7FBFF),
              Color(0xFFF4F9FF),
            ],
            stops: <double>[0, 0.38, 1],
          ),
        ),
        child: SafeArea(
          top: !widget.showAppBar,
          child: MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(0.92)),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 10, 18, 8),
              child: Column(
                children: <Widget>[
                  const _InterviewPageHeader(),
                  const SizedBox(height: 10),
                  _InterviewHeroCard(
                    position: _positionController.text.trim().isEmpty
                        ? '前端开发工程师'
                        : _positionController.text.trim(),
                    interviewType: AppFormatters.formatInterviewType(
                      _interviewType,
                    ),
                    difficulty: AppFormatters.formatDifficulty(_difficulty),
                    questionCount: _questionCount,
                    submitting: interview.isSubmitting,
                    onPositionTap: _showPositionEditor,
                    onTypeTap: () {
                      _showOptionPicker(
                        title: '选择面试类型',
                        value: _interviewType,
                        showLeadingIcons: false,
                        options: const <_PickerOption>[
                          _PickerOption(
                            'technical',
                            '技术面试',
                            Icons.code_rounded,
                          ),
                          _PickerOption(
                            'behavioral',
                            '行为面试',
                            Icons.person_outline,
                          ),
                          _PickerOption(
                            'comprehensive',
                            '综合面试',
                            Icons.dashboard_outlined,
                          ),
                        ],
                        onChanged: (value) =>
                            setState(() => _interviewType = value),
                      );
                    },
                    onDifficultyTap: () {
                      _showOptionPicker(
                        title: '选择难度',
                        value: _difficulty,
                        showLeadingIcons: false,
                        options: const <_PickerOption>[
                          _PickerOption('easy', '基础', Icons.spa_outlined),
                          _PickerOption(
                            'medium',
                            '进阶',
                            Icons.trending_up_rounded,
                          ),
                          _PickerOption(
                            'hard',
                            '困难',
                            Icons.local_fire_department_outlined,
                          ),
                        ],
                        onChanged: (value) =>
                            setState(() => _difficulty = value),
                      );
                    },
                    onMinus: () {
                      setState(() {
                        _questionCount = (_questionCount - 1).clamp(1, 10);
                      });
                    },
                    onPlus: () {
                      setState(() {
                        _questionCount = (_questionCount + 1).clamp(1, 10);
                      });
                    },
                    onStart: interview.isSubmitting ? null : _startInterview,
                  ),
                  const SizedBox(height: 10),
                  Expanded(
                    child: _RecentInterviewSection(
                      sessions: recentSessions,
                      onViewAll: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const InterviewHistoryScreen(),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _InterviewHomeStyle {
  static const Color pageBg = Color(0xFFF6FAFF);
  static const Color text = Color(0xFF0F1F3D);
  static const Color textMuted = Color(0xFF75829A);
  static const Color primary = Color(0xFF3B73F6);
  static const Color border = Color(0xFFE9F0FA);

  static const LinearGradient primaryGradient = LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: <Color>[Color(0xFF3F73F6), Color(0xFF11BDD1)],
  );

  static const BoxShadow softShadow = BoxShadow(
    color: Color(0x0E2B5B96),
    blurRadius: 26,
    offset: Offset(0, 12),
  );
}

class _InterviewPageHeader extends StatelessWidget {
  const _InterviewPageHeader();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 110,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          const Expanded(
            flex: 6,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'AI面试室',
                  style: TextStyle(
                    color: _InterviewHomeStyle.text,
                    fontSize: 28,
                    fontWeight: FontWeight.w900,
                    height: 1.1,
                  ),
                ),
                SizedBox(height: 8),
                Text(
                  '按岗位生成题目，支持文字和语音混合回答，结束后自动生成详细报告。',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: _InterviewHomeStyle.textMuted,
                    fontSize: 13,
                    height: 1.32,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Image.asset(
            'assets/images/ai面试.png',
            width: 120,
            height: 100,
            fit: BoxFit.contain,
          ),
        ],
      ),
    );
  }
}

class _InterviewHeroCard extends StatelessWidget {
  const _InterviewHeroCard({
    required this.position,
    required this.interviewType,
    required this.difficulty,
    required this.questionCount,
    required this.submitting,
    required this.onPositionTap,
    required this.onTypeTap,
    required this.onDifficultyTap,
    required this.onMinus,
    required this.onPlus,
    required this.onStart,
  });

  final String position;
  final String interviewType;
  final String difficulty;
  final int questionCount;
  final bool submitting;
  final VoidCallback onPositionTap;
  final VoidCallback onTypeTap;
  final VoidCallback onDifficultyTap;
  final VoidCallback onMinus;
  final VoidCallback onPlus;
  final VoidCallback? onStart;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 15, 14, 15),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.84),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white.withValues(alpha: 0.86)),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x102B5B96),
            blurRadius: 30,
            offset: Offset(0, 14),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.58),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xDDEAF0FA)),
            ),
            child: Column(
              children: <Widget>[
                _ConfigRow(
                  icon: Icons.work_outline_rounded,
                  iconColor: _InterviewHomeStyle.primary,
                  title: '目标岗位',
                  trailing: Text(
                    position,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.right,
                    style: const TextStyle(
                      color: _InterviewHomeStyle.textMuted,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  onTap: onPositionTap,
                ),
                const _ConfigDivider(),
                _ConfigRow(
                  icon: Icons.code_rounded,
                  iconColor: Color(0xFF14B8A6),
                  title: '面试类型',
                  trailing: _SoftBadge(
                    text: interviewType,
                    color: _InterviewHomeStyle.primary,
                  ),
                  onTap: onTypeTap,
                ),
                const _ConfigDivider(),
                _ConfigRow(
                  icon: Icons.bar_chart_rounded,
                  iconColor: Color(0xFFFF7A2F),
                  title: '难度',
                  trailing: _SoftBadge(
                    text: difficulty,
                    color: Color(0xFFFF7A2F),
                  ),
                  onTap: onDifficultyTap,
                ),
                const _ConfigDivider(),
                _ConfigRow(
                  icon: Icons.article_outlined,
                  iconColor: _InterviewHomeStyle.primary,
                  title: '题目数量',
                  trailing: _CounterControl(
                    value: questionCount,
                    onMinus: onMinus,
                    onPlus: onPlus,
                  ),
                  onTap: null,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            height: 46,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: onStart == null
                    ? null
                    : _InterviewHomeStyle.primaryGradient,
                color: onStart == null ? const Color(0xFFCBD5E1) : null,
                borderRadius: BorderRadius.circular(15),
                boxShadow: const <BoxShadow>[
                  BoxShadow(
                    color: Color(0x263F73F6),
                    blurRadius: 14,
                    offset: Offset(0, 6),
                  ),
                ],
              ),
              child: FilledButton.icon(
                onPressed: onStart,
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.transparent,
                  disabledBackgroundColor: Colors.transparent,
                  shadowColor: Colors.transparent,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(15),
                  ),
                ),
                icon: submitting
                    ? const SizedBox(
                        width: 17,
                        height: 17,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2,
                        ),
                      )
                    : const Icon(
                        Icons.play_arrow_rounded,
                        color: Colors.white,
                        size: 25,
                      ),
                label: Text(
                  submitting ? '创建中...' : '开始面试',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ConfigRow extends StatelessWidget {
  const _ConfigRow({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.trailing,
    required this.onTap,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final Widget trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
        child: Row(
          children: <Widget>[
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: iconColor.withValues(alpha: 0.11),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(icon, color: iconColor, size: 17),
            ),
            const SizedBox(width: 9),
            SizedBox(
              width: 60,
              child: Text(
                title,
                style: const TextStyle(
                  color: _InterviewHomeStyle.text,
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Align(alignment: Alignment.centerRight, child: trailing),
            ),
            if (onTap != null) ...const <Widget>[
              SizedBox(width: 4),
              Icon(
                Icons.chevron_right_rounded,
                color: _InterviewHomeStyle.textMuted,
                size: 20,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ConfigDivider extends StatelessWidget {
  const _ConfigDivider();

  @override
  Widget build(BuildContext context) {
    return const Divider(
      height: 1,
      indent: 48,
      endIndent: 10,
      color: _InterviewHomeStyle.border,
    );
  }
}

class _SoftBadge extends StatelessWidget {
  const _SoftBadge({required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 90),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _CounterControl extends StatelessWidget {
  const _CounterControl({
    required this.value,
    required this.onMinus,
    required this.onPlus,
  });

  final int value;
  final VoidCallback onMinus;
  final VoidCallback onPlus;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 88,
      height: 30,
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFF),
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: _InterviewHomeStyle.border),
      ),
      child: Row(
        children: <Widget>[
          _CounterButton(icon: Icons.remove_rounded, onTap: onMinus),
          Expanded(
            child: Center(
              child: Text(
                '$value',
                style: const TextStyle(
                  color: _InterviewHomeStyle.text,
                  fontSize: 14,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ),
          _CounterButton(icon: Icons.add_rounded, onTap: onPlus),
        ],
      ),
    );
  }
}

class _CounterButton extends StatelessWidget {
  const _CounterButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: SizedBox(
        width: 27,
        height: 30,
        child: Icon(icon, color: _InterviewHomeStyle.textMuted, size: 17),
      ),
    );
  }
}

class _RecentInterviewSection extends StatelessWidget {
  const _RecentInterviewSection({
    required this.sessions,
    required this.onViewAll,
  });

  final List<InterviewSession> sessions;
  final VoidCallback onViewAll;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.82),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: Colors.white.withValues(alpha: 0.84)),
        boxShadow: const <BoxShadow>[_InterviewHomeStyle.softShadow],
      ),
      child: Column(
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: const Color(0xFFEAF1FF),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.access_time_rounded,
                  color: _InterviewHomeStyle.primary,
                  size: 17,
                ),
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  '最近面试',
                  style: TextStyle(
                    color: _InterviewHomeStyle.text,
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: onViewAll,
                style: TextButton.styleFrom(
                  minimumSize: Size.zero,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 2,
                  ),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  textStyle: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                label: const Text('查看全部'),
                icon: const Icon(Icons.chevron_right_rounded, size: 18),
                iconAlignment: IconAlignment.end,
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (sessions.isEmpty)
            Expanded(
              child: Container(
                width: double.infinity,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFF),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: _InterviewHomeStyle.border),
                ),
                child: const Text(
                  '暂无面试记录，完成面试后会显示在这里',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: _InterviewHomeStyle.textMuted),
                ),
              ),
            )
          else
            Expanded(
              child: Column(
                children: <Widget>[
                  for (var index = 0; index < sessions.length; index++)
                    Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(
                          bottom: index == sessions.length - 1 ? 0 : 6,
                        ),
                        child: _RecentInterviewTile(session: sessions[index]),
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _RecentInterviewTile extends StatelessWidget {
  const _RecentInterviewTile({required this.session});

  final InterviewSession session;

  bool get _finished =>
      session.totalScore != null ||
      session.status == 'finished' ||
      session.status == 'completed';

  @override
  Widget build(BuildContext context) {
    final score = session.totalScore;
    final metaText =
        '${AppFormatters.formatInterviewType(session.interviewType)} · '
        '${AppFormatters.formatDifficulty(session.difficulty)} · '
        '${session.questionCount}题 · ${AppFormatters.formatDateTime(session.createdAt)}';
    return InkWell(
      borderRadius: BorderRadius.circular(15),
      onTap: () {
        Navigator.of(context).pushNamed(
          _finished ? AppRouter.interviewReport : AppRouter.interviewRoom,
          arguments: _finished
              ? InterviewReportArgs(sessionId: session.id)
              : InterviewRoomArgs(sessionId: session.id),
        );
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.66),
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: const Color(0xDDEAF0FA)),
        ),
        child: Row(
          children: <Widget>[
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: _InterviewHomeStyle.primary.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(11),
              ),
              child: const Icon(
                Icons.code_rounded,
                color: _InterviewHomeStyle.primary,
                size: 18,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    session.targetPosition,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: _InterviewHomeStyle.text,
                      fontSize: 13,
                      fontWeight: FontWeight.w900,
                      height: 1.08,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    metaText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: _InterviewHomeStyle.textMuted,
                      fontSize: 11,
                      height: 1.08,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: 68,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: _finished
                          ? const Color(0xFFE1FAF0)
                          : const Color(0xFFFFF1E4),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      _finished ? '已结束' : '进行中',
                      style: TextStyle(
                        color: _finished
                            ? const Color(0xFF16A876)
                            : const Color(0xFFE06A1A),
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        height: 1,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text.rich(
                    TextSpan(
                      children: <InlineSpan>[
                        TextSpan(
                          text: score == null ? '--' : score.toStringAsFixed(1),
                          style: const TextStyle(
                            color: _InterviewHomeStyle.primary,
                            fontSize: 17,
                            fontWeight: FontWeight.w900,
                            height: 1,
                          ),
                        ),
                        const TextSpan(
                          text: ' /100',
                          style: TextStyle(
                            color: _InterviewHomeStyle.textMuted,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            height: 1,
                          ),
                        ),
                      ],
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.clip,
                    textAlign: TextAlign.right,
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

class _PickerOption {
  const _PickerOption(this.value, this.label, this.icon);

  final String value;
  final String label;
  final IconData icon;
}
