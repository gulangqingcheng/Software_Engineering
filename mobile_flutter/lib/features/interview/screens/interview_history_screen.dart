import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../app/app_router.dart';
import '../../../core/utils/formatters.dart';
import '../models/interview_models.dart';
import '../providers/interview_provider.dart';

class _HistoryStyle {
  static const Color pageBg = Color(0xFFF5FAFF);
  static const Color text = Color(0xFF0F1F3D);
  static const Color textMuted = Color(0xFF7A869A);
  static const Color primary = Color(0xFF3B73F6);
  static const Color border = Color(0xFFE4ECF7);

  static const LinearGradient statGradient = LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: <Color>[Color(0xFF3F73F6), Color(0xFF8B5CF6)],
  );

  static const BoxShadow softShadow = BoxShadow(
    color: Color(0x122B5B96),
    blurRadius: 24,
    offset: Offset(0, 10),
  );
}

class InterviewHistoryScreen extends StatefulWidget {
  const InterviewHistoryScreen({super.key});

  @override
  State<InterviewHistoryScreen> createState() => _InterviewHistoryScreenState();
}

class _InterviewHistoryScreenState extends State<InterviewHistoryScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<InterviewProvider>().loadHistory();
    });
  }

  Future<void> _loadMore() {
    return context.read<InterviewProvider>().loadHistory(append: true);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<InterviewProvider>();
    final sessions = provider.historySessions;

    return Scaffold(
      backgroundColor: _HistoryStyle.pageBg,
      appBar: AppBar(
        backgroundColor: _HistoryStyle.pageBg,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            color: _HistoryStyle.text,
          ),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const Text(
          '面试历史',
          style: TextStyle(
            color: _HistoryStyle.text,
            fontSize: 24,
            fontWeight: FontWeight.w900,
          ),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: () => context.read<InterviewProvider>().loadHistory(),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(22, 24, 22, 36),
          children: <Widget>[
            _HistoryStatCard(
              total: provider.historyTotal,
              completed: provider.completedInterviewCount,
              average: provider.averageScore == 0
                  ? '0'
                  : provider.averageScore.toStringAsFixed(0),
            ),
            const SizedBox(height: 22),
            if (provider.isLoading && sessions.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 80),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (sessions.isEmpty)
              const _EmptyHistoryCard()
            else
              ...sessions.map((session) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 18),
                  child: _HistoryCard(session: session),
                );
              }),
            if (sessions.isNotEmpty && provider.hasMoreHistory)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: OutlinedButton(
                  onPressed: provider.isLoading ? null : _loadMore,
                  child: provider.isLoading
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('加载更多'),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _HistoryStatCard extends StatelessWidget {
  const _HistoryStatCard({
    required this.total,
    required this.completed,
    required this.average,
  });

  final int total;
  final int completed;
  final String average;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 116,
      padding: const EdgeInsets.symmetric(horizontal: 18),
      decoration: BoxDecoration(
        gradient: _HistoryStyle.statGradient,
        borderRadius: BorderRadius.circular(28),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x303F73F6),
            blurRadius: 26,
            offset: Offset(0, 12),
          ),
        ],
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: _HistoryStat(title: '总记录', value: '$total'),
          ),
          Expanded(
            child: _HistoryStat(title: '已完成', value: '$completed'),
          ),
          Expanded(
            child: _HistoryStat(title: '平均分', value: average),
          ),
        ],
      ),
    );
  }
}

class _HistoryStat extends StatelessWidget {
  const _HistoryStat({required this.title, required this.value});

  final String title;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 31,
            fontWeight: FontWeight.w900,
            height: 1,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          title,
          style: const TextStyle(
            color: Color(0xDFFFFFFF),
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _HistoryCard extends StatelessWidget {
  const _HistoryCard({required this.session});

  final InterviewSession session;

  bool get _isFinished =>
      session.totalScore != null ||
      session.status == 'finished' ||
      session.status == 'completed';

  @override
  Widget build(BuildContext context) {
    final score = session.totalScore;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(28),
        onTap: () {
          Navigator.of(context).pushNamed(
            _isFinished ? AppRouter.interviewReport : AppRouter.interviewRoom,
            arguments: _isFinished
                ? InterviewReportArgs(sessionId: session.id)
                : InterviewRoomArgs(sessionId: session.id),
          );
        },
        child: Container(
          padding: const EdgeInsets.fromLTRB(18, 17, 18, 16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: _HistoryStyle.border),
            boxShadow: const <BoxShadow>[_HistoryStyle.softShadow],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(
                    child: Text(
                      session.targetPosition,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: _HistoryStyle.text,
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  _StatusBadge(session: session),
                ],
              ),
              const SizedBox(height: 12),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: Row(
                  children: <Widget>[
                    _MetaChip(
                      text: AppFormatters.formatInterviewType(
                        session.interviewType,
                      ),
                    ),
                    const SizedBox(width: 6),
                    _MetaChip(
                      text: AppFormatters.formatDifficulty(session.difficulty),
                    ),
                    const SizedBox(width: 6),
                    _MetaChip(text: '${session.questionCount} 题'),
                    const SizedBox(width: 6),
                    _MetaChip(
                      text: AppFormatters.formatAnswerMode(session.answerMode),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 13),
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      '创建于 ${AppFormatters.formatDateTime(session.createdAt)}',
                      style: const TextStyle(
                        color: _HistoryStyle.textMuted,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  if (_isFinished && score != null) ...<Widget>[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEAF3FF),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        '${score.toStringAsFixed(0)} 分',
                        style: const TextStyle(
                          color: _HistoryStyle.primary,
                          fontSize: 13,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: _HistoryStyle.text,
                    size: 26,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.session});

  final InterviewSession session;

  @override
  Widget build(BuildContext context) {
    final isFinished =
        session.totalScore != null ||
        session.status == 'finished' ||
        session.status == 'completed';
    if (isFinished) {
      return _StatusPill(
        text: '已结束',
        backgroundColor: const Color(0xFFEAFBF2),
        textColor: const Color(0xFF18A866),
      );
    }

    return const _StatusPill(
      text: '进行中',
      backgroundColor: Color(0xFFFFF4E7),
      textColor: Color(0xFFD97706),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({
    required this.text,
    required this.backgroundColor,
    required this.textColor,
  });

  final String text;
  final Color backgroundColor;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: textColor,
          fontSize: 12,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }
}

class _MetaChip extends StatelessWidget {
  const _MetaChip({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: const Color(0xFFF5F8FC),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: Color(0xFF5F6B7A),
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _EmptyHistoryCard extends StatelessWidget {
  const _EmptyHistoryCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(30),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: _HistoryStyle.border),
        boxShadow: const <BoxShadow>[_HistoryStyle.softShadow],
      ),
      child: const Column(
        children: <Widget>[
          Icon(Icons.history_rounded, color: _HistoryStyle.primary, size: 42),
          SizedBox(height: 14),
          Text(
            '还没有面试记录',
            style: TextStyle(
              color: _HistoryStyle.text,
              fontSize: 16,
              fontWeight: FontWeight.w900,
            ),
          ),
          SizedBox(height: 8),
          Text(
            '完成第一场面试后，这里会展示历史记录和报告入口。',
            textAlign: TextAlign.center,
            style: TextStyle(color: _HistoryStyle.textMuted, height: 1.5),
          ),
        ],
      ),
    );
  }
}
