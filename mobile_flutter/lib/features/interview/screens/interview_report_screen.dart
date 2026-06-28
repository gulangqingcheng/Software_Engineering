import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../app/app_router.dart';
import '../../../core/services/api_client.dart';
import '../../../core/services/interview_service.dart';
import '../../../core/utils/formatters.dart';
import '../models/interview_models.dart';
import '../providers/interview_provider.dart';

class InterviewReportScreen extends StatefulWidget {
  const InterviewReportScreen({super.key, required this.sessionId});

  final int sessionId;

  @override
  State<InterviewReportScreen> createState() => _InterviewReportScreenState();
}

class _InterviewReportScreenState extends State<InterviewReportScreen> {
  static const MethodChannel _shareChannel = MethodChannel(
    'mobile_flutter/share',
  );

  bool _loading = true;
  bool _sharing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadReport();
    });
  }

  Future<void> _loadReport() async {
    setState(() {
      _loading = true;
    });

    try {
      await context.read<InterviewProvider>().loadReport(widget.sessionId);
    } on ApiException catch (error) {
      _showMessage(error.message);
    } catch (_) {
      _showMessage('加载报告失败，请稍后重试');
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _shareReport() async {
    if (_sharing) {
      return;
    }
    setState(() {
      _sharing = true;
    });
    try {
      final bytes = await InterviewService().downloadReportDocx(
        widget.sessionId,
      );
      if (bytes.isEmpty) {
        _showMessage('报告文件为空，请稍后重试');
        return;
      }
      await _shareChannel.invokeMethod<void>('shareReport', <String, Object>{
        'fileName': '面试报告_${widget.sessionId}.docx',
        'bytes': Uint8List.fromList(bytes),
        'mimeType':
            'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
        'title': '分享面试报告',
      });
    } on ApiException catch (error) {
      _showMessage(error.message);
    } on PlatformException catch (error) {
      _showMessage(error.message ?? '分享失败，请稍后重试');
    } catch (_) {
      _showMessage('分享失败，请稍后重试');
    } finally {
      if (mounted) {
        setState(() {
          _sharing = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final providerReport = context.watch<InterviewProvider>().currentReport;
    final report = providerReport?.sessionId == widget.sessionId
        ? providerReport
        : null;

    return Scaffold(
      backgroundColor: _ReportStyle.pageBg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            color: _ReportStyle.text,
          ),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const Text(
          '面试报告',
          style: TextStyle(
            color: _ReportStyle.text,
            fontSize: 22,
            fontWeight: FontWeight.w900,
          ),
        ),
      ),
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
          ),
        ),
        child: _loading && report == null
            ? const Center(child: CircularProgressIndicator())
            : report == null
            ? _NoReportState(onRetry: _loadReport)
            : Column(
                children: <Widget>[
                  Expanded(
                    child: RefreshIndicator(
                      onRefresh: _loadReport,
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 18),
                        children: <Widget>[
                          _ScoreOverviewCard(report: report),
                          if (report.dimensionScores.isNotEmpty) ...<Widget>[
                            const SizedBox(height: 14),
                            _DimensionBoard(scores: report.dimensionScores),
                          ],
                          const SizedBox(height: 14),
                          _DiagnosisGrid(report: report),
                          const SizedBox(height: 14),
                          _SuggestionCard(
                            title: '改进建议',
                            icon: Icons.rocket_launch_rounded,
                            items: report.suggestions.isNotEmpty
                                ? report.suggestions
                                : report.actionPlan,
                            emptyText: '暂无改进建议',
                          ),
                          if (report.actionPlan.isNotEmpty &&
                              report.suggestions.isNotEmpty) ...<Widget>[
                            const SizedBox(height: 14),
                            _SuggestionCard(
                              title: '行动计划',
                              icon: Icons.flag_rounded,
                              items: report.actionPlan,
                              emptyText: '暂无行动计划',
                            ),
                          ],
                          if (report.turnPerformance.isNotEmpty) ...<Widget>[
                            const SizedBox(height: 14),
                            _TurnPerformanceSection(
                              turns: report.turnPerformance,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  _ReportActions(onShare: _shareReport, sharing: _sharing),
                ],
              ),
      ),
    );
  }
}

class _ReportStyle {
  static const Color pageBg = Color(0xFFF5FAFF);
  static const Color text = Color(0xFF0F1F3D);
  static const Color textMuted = Color(0xFF6B7280);
  static const Color primary = Color(0xFF3478F6);
  static const Color border = Color(0xFFE4ECF7);

  static const LinearGradient primaryGradient = LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: <Color>[Color(0xFF3F73F6), Color(0xFF11BDD1)],
  );

  static const BoxShadow softShadow = BoxShadow(
    color: Color(0x142B5B96),
    blurRadius: 26,
    offset: Offset(0, 12),
  );
}

class _ScoreOverviewCard extends StatelessWidget {
  const _ScoreOverviewCard({required this.report});

  final InterviewReport report;

  String get _bestText {
    if (report.strengths.isNotEmpty) return report.strengths.first;
    return '具备扎实基础，表达较清晰。';
  }

  String get _weakText {
    if (report.weaknesses.isNotEmpty) return report.weaknesses.first;
    return '建议继续加强技术深度和案例表达。';
  }

  String get _suggestionText {
    if (report.suggestions.isNotEmpty) return report.suggestions.first;
    if (report.actionPlan.isNotEmpty) return report.actionPlan.first;
    return '结合逐题反馈补充项目细节和量化结果。';
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        _GlassCard(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
          child: Column(
            children: <Widget>[
              SizedBox(
                height: 210,
                child: Center(
                  child: _AnimatedScoreRing(score: report.totalScore),
                ),
              ),
              if ((report.summary).trim().isNotEmpty) ...<Widget>[
                const SizedBox(height: 18),
                Text(report.summary, style: _ReportText.body),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),
        _GlassCard(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
          child: Column(
            children: <Widget>[
              _HeroNote(
                icon: Icons.star_rounded,
                color: const Color(0xFF20C777),
                title: '优势亮点',
                content: _bestText,
              ),
              const SizedBox(height: 16),
              _HeroNote(
                icon: Icons.trending_up_rounded,
                color: const Color(0xFFFFA22E),
                title: '待提升项',
                content: _weakText,
              ),
              const SizedBox(height: 16),
              _HeroNote(
                icon: Icons.lightbulb_rounded,
                color: const Color(0xFF7C5CFF),
                title: '总体建议',
                content: _suggestionText,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _AnimatedScoreRing extends StatelessWidget {
  const _AnimatedScoreRing({required this.score});

  final double score;

  @override
  Widget build(BuildContext context) {
    final target = score.clamp(0, 100).toDouble();
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: target),
      duration: const Duration(milliseconds: 1100),
      curve: Curves.easeOutCubic,
      builder: (context, value, _) {
        return AspectRatio(
          aspectRatio: 1,
          child: CustomPaint(
            painter: _ScoreRingPainter(value / 100),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  const Text(
                    '综合评分',
                    style: TextStyle(
                      color: _ReportStyle.text,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    value.toStringAsFixed(1),
                    style: const TextStyle(
                      color: _ReportStyle.primary,
                      fontSize: 42,
                      fontWeight: FontWeight.w900,
                      height: 1,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    '/100',
                    style: TextStyle(
                      color: _ReportStyle.textMuted,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ScoreRingPainter extends CustomPainter {
  const _ScoreRingPainter(this.progress);

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * 0.105;
    final radius = (size.width - stroke) / 2;
    final center = Offset(size.width / 2, size.height / 2);
    final rect = Rect.fromCircle(center: center, radius: radius);

    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFFEAF1FF);

    final progressPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..shader = _ReportStyle.primaryGradient.createShader(rect);

    canvas.drawCircle(center, radius, track);
    canvas.drawArc(
      rect,
      -math.pi / 2,
      math.pi * 2 * progress.clamp(0, 1),
      false,
      progressPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _ScoreRingPainter oldDelegate) {
    return oldDelegate.progress != progress;
  }
}

class _HeroNote extends StatelessWidget {
  const _HeroNote({
    required this.icon,
    required this.color,
    required this.title,
    required this.content,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String content;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.16),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: color, size: 22),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(title, style: _ReportText.sectionTitle),
              const SizedBox(height: 4),
              Text(
                content,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: _ReportText.body,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _DimensionBoard extends StatelessWidget {
  const _DimensionBoard({required this.scores});

  final Map<String, double> scores;

  @override
  Widget build(BuildContext context) {
    return _GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Text('各维度表现', style: _ReportText.cardTitle),
          const SizedBox(height: 14),
          LayoutBuilder(
            builder: (context, constraints) {
              return Wrap(
                spacing: 10,
                runSpacing: 10,
                children: scores.entries.map((entry) {
                  final width = (constraints.maxWidth - 10) / 2;
                  return SizedBox(
                    width: width,
                    child: _DimensionTile(
                      label: AppFormatters.dimensionLabel(entry.key),
                      score: entry.value,
                    ),
                  );
                }).toList(),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _DimensionTile extends StatelessWidget {
  const _DimensionTile({required this.label, required this.score});

  final String label;
  final double score;

  @override
  Widget build(BuildContext context) {
    final clamped = score.clamp(0, 100).toDouble();
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FBFF),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _ReportStyle.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: _ReportStyle.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.auto_graph_rounded,
                  color: _ReportStyle.primary,
                  size: 19,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: _ReportText.tileTitle,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            clamped.toStringAsFixed(1),
            style: const TextStyle(
              color: _ReportStyle.text,
              fontSize: 17,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: clamped / 100,
              minHeight: 7,
              backgroundColor: const Color(0xFFE8EEF7),
              valueColor: const AlwaysStoppedAnimation<Color>(
                _ReportStyle.primary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DiagnosisGrid extends StatelessWidget {
  const _DiagnosisGrid({required this.report});

  final InterviewReport report;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Expanded(
          child: _DiagnosisCard(
            title: '优势',
            icon: Icons.thumb_up_rounded,
            color: const Color(0xFF16A876),
            items: report.strengths,
            emptyText: '暂无优势总结',
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _DiagnosisCard(
            title: '不足',
            icon: Icons.thumb_down_rounded,
            color: const Color(0xFFE25569),
            items: report.weaknesses,
            emptyText: '暂无待改进项',
          ),
        ),
      ],
    );
  }
}

class _DiagnosisCard extends StatelessWidget {
  const _DiagnosisCard({
    required this.title,
    required this.icon,
    required this.color,
    required this.items,
    required this.emptyText,
  });

  final String title;
  final IconData icon;
  final Color color;
  final List<String> items;
  final String emptyText;

  @override
  Widget build(BuildContext context) {
    final visibleItems = items.isEmpty ? <String>[emptyText] : items;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.18)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              CircleAvatar(
                radius: 18,
                backgroundColor: color,
                child: Icon(icon, color: Colors.white, size: 18),
              ),
              const SizedBox(width: 9),
              Text(
                title,
                style: TextStyle(
                  color: color,
                  fontSize: 17,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...visibleItems.take(4).map((item) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 9),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Icon(Icons.circle, color: color, size: 7),
                  ),
                  const SizedBox(width: 9),
                  Expanded(child: Text(item, style: _ReportText.body)),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}

class _SuggestionCard extends StatelessWidget {
  const _SuggestionCard({
    required this.title,
    required this.icon,
    required this.items,
    required this.emptyText,
  });

  final String title;
  final IconData icon;
  final List<String> items;
  final String emptyText;

  @override
  Widget build(BuildContext context) {
    final visibleItems = items.isEmpty ? <String>[emptyText] : items;
    return _GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              CircleAvatar(
                radius: 18,
                backgroundColor: const Color(0xFFEAF3FF),
                child: Icon(icon, color: _ReportStyle.primary, size: 19),
              ),
              const SizedBox(width: 10),
              Text(title, style: _ReportText.cardTitle),
            ],
          ),
          const SizedBox(height: 12),
          ...visibleItems.asMap().entries.map((entry) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Container(
                    width: 22,
                    height: 22,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(
                      color: _ReportStyle.primary,
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      '${entry.key + 1}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(child: Text(entry.value, style: _ReportText.body)),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}

class _TurnPerformanceSection extends StatelessWidget {
  const _TurnPerformanceSection({required this.turns});

  final List<InterviewTurnPerformance> turns;

  @override
  Widget build(BuildContext context) {
    return _GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Text('逐题评分详情', style: _ReportText.cardTitle),
          const SizedBox(height: 12),
          ...turns.map((turn) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _TurnPerformanceCard(turn: turn),
            );
          }),
        ],
      ),
    );
  }
}

class _TurnPerformanceCard extends StatelessWidget {
  const _TurnPerformanceCard({required this.turn});

  final InterviewTurnPerformance turn;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FBFF),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _ReportStyle.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  '第 ${turn.questionIndex} 题',
                  style: _ReportText.tileTitle,
                ),
              ),
              _ScorePill(score: turn.score),
            ],
          ),
          const SizedBox(height: 10),
          _LabelText(label: '问题', value: turn.question),
          if ((turn.answer ?? '').isNotEmpty) ...<Widget>[
            const SizedBox(height: 10),
            _LabelText(label: '回答', value: turn.answer!),
          ],
          const SizedBox(height: 10),
          _LabelText(label: '评价', value: turn.feedback),
          const SizedBox(height: 10),
          _LabelText(label: '建议', value: turn.suggestion),
        ],
      ),
    );
  }
}

class _ScorePill extends StatelessWidget {
  const _ScorePill({required this.score});

  final double score;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFFEAF3FF),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        '${score.toStringAsFixed(0)} 分',
        style: const TextStyle(
          color: _ReportStyle.primary,
          fontSize: 13,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }
}

class _LabelText extends StatelessWidget {
  const _LabelText({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label,
          style: const TextStyle(
            color: _ReportStyle.textMuted,
            fontSize: 12,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 4),
        Text(value, style: _ReportText.body),
      ],
    );
  }
}

class _GlassCard extends StatelessWidget {
  const _GlassCard({
    required this.child,
    this.padding = const EdgeInsets.all(16),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.88),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: Colors.white.withValues(alpha: 0.86)),
        boxShadow: const <BoxShadow>[_ReportStyle.softShadow],
      ),
      child: child,
    );
  }
}

class _ReportActions extends StatelessWidget {
  const _ReportActions({required this.onShare, required this.sharing});

  final VoidCallback onShare;
  final bool sharing;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.94),
        border: const Border(top: BorderSide(color: _ReportStyle.border)),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: <Widget>[
            Expanded(
              child: SizedBox(
                height: 44,
                child: OutlinedButton.icon(
                  onPressed: sharing ? null : onShare,
                  style: OutlinedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: _ReportStyle.primary,
                    side: const BorderSide(
                      color: _ReportStyle.primary,
                      width: 1.3,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    textStyle: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  icon: sharing
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.ios_share_rounded, size: 20),
                  label: Text(sharing ? '准备中' : '分享报告'),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: SizedBox(
                height: 44,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: _ReportStyle.primaryGradient,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: FilledButton.icon(
                    onPressed: () => AppRouter.openShell(context, index: 1),
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.transparent,
                      foregroundColor: Colors.white,
                      shadowColor: Colors.transparent,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      textStyle: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    icon: const Icon(Icons.play_arrow_rounded, size: 22),
                    label: const Text('再次面试'),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NoReportState extends StatelessWidget {
  const _NoReportState({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: _GlassCard(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Icon(
                Icons.description_outlined,
                color: _ReportStyle.primary,
                size: 42,
              ),
              const SizedBox(height: 12),
              const Text(
                '暂无可用报告',
                style: TextStyle(
                  color: _ReportStyle.text,
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                '当前历史记录里还没有已生成报告。请确认面试已结束，或稍后重新加载。',
                textAlign: TextAlign.center,
                style: _ReportText.body,
              ),
              const SizedBox(height: 16),
              FilledButton(onPressed: onRetry, child: const Text('重新加载')),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReportText {
  static const TextStyle cardTitle = TextStyle(
    color: _ReportStyle.text,
    fontSize: 18,
    fontWeight: FontWeight.w900,
  );

  static const TextStyle sectionTitle = TextStyle(
    color: _ReportStyle.text,
    fontSize: 15,
    fontWeight: FontWeight.w900,
  );

  static const TextStyle tileTitle = TextStyle(
    color: _ReportStyle.text,
    fontSize: 14,
    fontWeight: FontWeight.w900,
    height: 1.25,
  );

  static const TextStyle body = TextStyle(
    color: _ReportStyle.textMuted,
    fontSize: 13,
    height: 1.55,
    fontWeight: FontWeight.w500,
  );
}
