import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../app/app_router.dart';
import '../../../features/auth/providers/auth_provider.dart';
import '../../../features/auth/screens/login_screen.dart';
import '../../../features/interview/providers/interview_provider.dart';
import '../../../shared/widgets/mobile_design.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, this.embedded = false});

  final bool embedded;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  int? _loadedUserId;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final userId = context.watch<AuthProvider>().user?.id;
    if (_loadedUserId == userId) {
      return;
    }
    _loadedUserId = userId;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      final interview = context.read<InterviewProvider>();
      interview.bindUser(userId);
      if (userId != null) {
        interview.loadHistory();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final interview = context.watch<InterviewProvider>();

    final username = auth.user?.username ?? 'admin';
    final content = Scaffold(
      backgroundColor: MobileColors.pageBg,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 104),
          children: <Widget>[
            const _CenteredProfileTitle(),
            _ProfileHeaderCard(
              username: username,
              onTap: () {
                Navigator.of(context).pushNamed(AppRouter.profileInfo);
              },
            ),
            const SizedBox(height: 14),
            _UserStatsCard(interview: interview),
            const SizedBox(height: 14),
            _MoreServicesCard(
              onHistoryTap: () {
                Navigator.of(context).pushNamed(AppRouter.interviewHistory);
              },
              onLogout: _handleLogout,
              onAbout: _showAbout,
            ),
          ],
        ),
      ),
    );

    if (widget.embedded) {
      return content;
    }

    return content;
  }

  Future<void> _handleLogout() async {
    await context.read<AuthProvider>().logout();
    if (!mounted) {
      return;
    }
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
      (_) => false,
    );
  }

  void _showAbout() {
    showDialog<void>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('关于智能面试助手'),
          content: const Text(
            '版本 1.0.0\n\n智能面试助手是一款面向求职练习场景的智能模拟面试工具，帮助用户练习答题、获取反馈并沉淀个人复盘报告。',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('知道了'),
            ),
          ],
        );
      },
    );
  }
}

class _CenteredProfileTitle extends StatelessWidget {
  const _CenteredProfileTitle();

  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      height: 58,
      child: Center(
        child: Text(
          '我的',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: MobileColors.text,
            fontSize: 26,
            fontWeight: FontWeight.w900,
            height: 1.1,
          ),
        ),
      ),
    );
  }
}

class _ProfileHeaderCard extends StatelessWidget {
  const _ProfileHeaderCard({required this.username, required this.onTap});

  final String username;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final initial = username.isEmpty
        ? 'A'
        : username.characters.first.toUpperCase();

    return AppSurfaceCard(
      padding: EdgeInsets.zero,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: SizedBox(
            height: 72,
            child: Stack(
              alignment: Alignment.center,
              children: <Widget>[
                Positioned(
                  left: 0,
                  child: CircleAvatar(
                    radius: 34,
                    backgroundColor: MobileColors.primary,
                    child: Text(
                      initial,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 78),
                  child: Text(
                    username,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: MobileColors.text,
                      fontSize: 23,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                const Positioned(
                  right: 0,
                  child: Icon(
                    Icons.chevron_right_rounded,
                    color: MobileColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _UserStatsCard extends StatelessWidget {
  const _UserStatsCard({required this.interview});

  final InterviewProvider interview;

  @override
  Widget build(BuildContext context) {
    final completed = interview.completedInterviewCount;
    final average = interview.averageScore == 0
        ? '0'
        : interview.averageScore.toStringAsFixed(1);

    return AppSurfaceCard(
      child: Row(
        children: <Widget>[
          _ProfileStat(
            icon: Icons.article_outlined,
            value: '$completed',
            label: '完成面试',
            color: MobileColors.primary,
          ),
          _verticalDivider(),
          _ProfileStat(
            icon: Icons.check_box_outlined,
            value: average,
            label: '平均得分',
            color: MobileColors.green,
          ),
          _verticalDivider(),
          _ProfileStat(
            icon: Icons.auto_graph_rounded,
            value: '${interview.historySessions.length}',
            label: '面试记录',
            color: MobileColors.purple,
          ),
        ],
      ),
    );
  }

  Widget _verticalDivider() {
    return Container(width: 1, height: 58, color: MobileColors.border);
  }
}

class _ProfileStat extends StatelessWidget {
  const _ProfileStat({
    required this.icon,
    required this.value,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String value;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: <Widget>[
          SoftIconBox(icon: icon, color: color, size: 38, iconSize: 21),
          const SizedBox(height: 8),
          Text(
            value,
            style: const TextStyle(
              color: MobileColors.text,
              fontSize: 20,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            style: const TextStyle(color: MobileColors.textMuted, fontSize: 13),
          ),
        ],
      ),
    );
  }
}

class _MoreServicesCard extends StatelessWidget {
  const _MoreServicesCard({
    required this.onHistoryTap,
    required this.onLogout,
    required this.onAbout,
  });

  final VoidCallback onHistoryTap;
  final VoidCallback onLogout;
  final VoidCallback onAbout;

  @override
  Widget build(BuildContext context) {
    return AppSurfaceCard(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Text(
            '更多服务',
            style: TextStyle(
              color: MobileColors.text,
              fontSize: 18,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 12),
          _ServiceListTile(
            icon: Icons.history,
            title: '面试历史',
            trailingText: '查看报告',
            onTap: onHistoryTap,
          ),
          _ServiceListTile(
            icon: Icons.info_outline,
            title: '关于我们',
            onTap: onAbout,
          ),
          _ServiceListTile(
            icon: Icons.logout,
            title: '退出登录',
            titleColor: const Color(0xFFEF4444),
            onTap: onLogout,
            showDivider: false,
          ),
        ],
      ),
    );
  }
}

class _ServiceListTile extends StatelessWidget {
  const _ServiceListTile({
    required this.icon,
    required this.title,
    required this.onTap,
    this.trailingText,
    this.titleColor = MobileColors.text,
    this.showDivider = true,
  });

  final IconData icon;
  final String title;
  final VoidCallback onTap;
  final String? trailingText;
  final Color titleColor;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Column(
        children: <Widget>[
          SizedBox(
            height: 50,
            child: Row(
              children: <Widget>[
                Icon(icon, color: const Color(0xFF42577A), size: 23),
                const SizedBox(width: 13),
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      color: titleColor,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (trailingText != null)
                  Text(
                    trailingText!,
                    style: const TextStyle(
                      color: MobileColors.textMuted,
                      fontSize: 13,
                    ),
                  ),
                const SizedBox(width: 8),
                const Icon(Icons.chevron_right, color: MobileColors.textMuted),
              ],
            ),
          ),
          if (showDivider) const Divider(height: 1, color: MobileColors.border),
        ],
      ),
    );
  }
}
