import 'dart:convert';

import 'package:flutter/material.dart';

import '../../../core/services/api_client.dart';
import '../../../shared/widgets/mobile_design.dart';

class QuestionBankScreen extends StatefulWidget {
  const QuestionBankScreen({super.key});

  @override
  State<QuestionBankScreen> createState() => _QuestionBankScreenState();
}

class _QuestionBankScreenState extends State<QuestionBankScreen> {
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final List<_QuestionItem> _questions = <_QuestionItem>[];
  static const int _pageSize = 10;
  int _page = 1;
  String _category = '';
  String _difficulty = '';
  bool _loading = false;
  bool _loadingMore = false;
  bool _hasMore = true;
  bool _showBackTop = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_handleScroll);
    _loadQuestions();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _handleScroll() {
    final showBackTop =
        _scrollController.hasClients && _scrollController.offset > 520;
    if (showBackTop != _showBackTop) {
      setState(() {
        _showBackTop = showBackTop;
      });
    }
    if (!_scrollController.hasClients ||
        !_hasMore ||
        _loading ||
        _loadingMore) {
      return;
    }
    final position = _scrollController.position;
    if (position.pixels >= position.maxScrollExtent - 260) {
      _loadQuestions(loadMore: true);
    }
  }

  Future<void> _loadQuestions({bool loadMore = false}) async {
    if (loadMore && (!_hasMore || _loadingMore)) {
      return;
    }
    setState(() {
      if (loadMore) {
        _loadingMore = true;
      } else {
        _loading = true;
        _page = 1;
        _hasMore = true;
      }
      _error = null;
    });

    try {
      final page = loadMore ? _page + 1 : 1;
      final params = <String, String>{
        'page': '$page',
        'page_size': '$_pageSize',
        'mine': 'true',
        if (_searchController.text.trim().isNotEmpty)
          'keyword': _searchController.text.trim(),
        if (_category.isNotEmpty) 'category': _category,
        if (_difficulty.isNotEmpty) 'difficulty': _difficulty,
      };
      final path = Uri(
        path: '/api/v1/question/library',
        queryParameters: params,
      ).toString();
      final response = await ApiClient.instance.getJson(path);
      final payload = response['data'] as Map<String, dynamic>;
      final rows = payload['items'] ?? payload['data'] ?? <dynamic>[];
      final items = (rows as List<dynamic>)
          .whereType<Map<String, dynamic>>()
          .map(_QuestionItem.fromJson)
          .toList();
      if (loadMore) {
        _questions.addAll(items);
        _page = page;
      } else {
        _questions
          ..clear()
          ..addAll(items);
        _page = 1;
      }
      final total = (payload['total'] as num?)?.toInt();
      _hasMore = total != null
          ? _questions.length < total
          : items.length >= _pageSize;
    } on ApiException catch (error) {
      _error = error.message;
    } catch (_) {
      _error = '题库加载失败，请稍后重试';
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
          _loadingMore = false;
        });
      }
    }
  }

  void _openQuestion(_QuestionItem item) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return _QuestionDetailSheet(item: item);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: MobileColors.pageBg,
      floatingActionButton: _showBackTop
          ? FloatingActionButton.small(
              backgroundColor: MobileColors.primary,
              foregroundColor: Colors.white,
              onPressed: () {
                _scrollController.animateTo(
                  0,
                  duration: const Duration(milliseconds: 320),
                  curve: Curves.easeOutCubic,
                );
              },
              child: const Icon(Icons.keyboard_arrow_up_rounded),
            )
          : null,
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
          child: MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(0.92)),
            child: RefreshIndicator(
              onRefresh: () => _loadQuestions(),
              child: ListView(
                controller: _scrollController,
                padding: const EdgeInsets.fromLTRB(18, 10, 18, 82),
                children: <Widget>[
                  const _QuestionBankHeader(),
                  const SizedBox(height: 10),
                  _SearchBar(
                    controller: _searchController,
                    onSubmitted: (_) => _loadQuestions(),
                  ),
                  const SizedBox(height: 10),
                  _FilterTabs(
                    category: _category,
                    difficulty: _difficulty,
                    onCategoryChanged: (value) {
                      setState(() {
                        _category = value;
                      });
                      _loadQuestions();
                    },
                    onDifficultyChanged: (value) {
                      setState(() {
                        _difficulty = value;
                      });
                      _loadQuestions();
                    },
                  ),
                  const SizedBox(height: 12),
                  if (_loading && _questions.isEmpty)
                    const Padding(
                      padding: EdgeInsets.only(top: 80),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (_error != null)
                    _EmptyState(text: _error!, onRetry: _loadQuestions)
                  else if (_questions.isEmpty)
                    _EmptyState(
                      text: '暂无题目，网页端新增或生成题目后会同步到这里',
                      onRetry: _loadQuestions,
                    )
                  else
                    ..._questions.asMap().entries.map((entry) {
                      return _QuestionCard(
                        index: entry.key + 1,
                        item: entry.value,
                        onTap: () => _openQuestion(entry.value),
                      );
                    }),
                  if (_loadingMore)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 18),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (!_hasMore && _questions.isNotEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 18),
                      child: Center(
                        child: Text(
                          '已经到底了',
                          style: TextStyle(color: MobileColors.textMuted),
                        ),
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

class _QuestionItem {
  const _QuestionItem({
    required this.id,
    required this.question,
    required this.answer,
    required this.category,
    required this.difficulty,
    required this.tags,
    required this.source,
  });

  final int? id;
  final String question;
  final String answer;
  final String category;
  final String difficulty;
  final List<String> tags;
  final String source;

  factory _QuestionItem.fromJson(Map<String, dynamic> json) {
    final embedded = _parseEmbedded(json);
    final tags = embedded['tags'] ?? json['tags'];
    return _QuestionItem(
      id: (json['id'] as num?)?.toInt(),
      question: '${embedded['question'] ?? json['question'] ?? ''}'.trim(),
      answer:
          '${embedded['reference_answer'] ?? embedded['answer'] ?? json['reference_answer'] ?? json['answer'] ?? ''}'
              .trim(),
      category: '${embedded['category'] ?? json['category'] ?? 'general'}',
      difficulty: '${embedded['difficulty'] ?? json['difficulty'] ?? 'medium'}',
      tags: tags is List
          ? tags
                .map((item) => '$item')
                .where((item) => item.isNotEmpty)
                .toList()
          : <String>[],
      source: '${json['source'] ?? ''}',
    );
  }

  static Map<String, dynamic> _parseEmbedded(Map<String, dynamic> json) {
    for (final key in <String>['question', 'reference_answer', 'answer']) {
      final text = '${json[key] ?? ''}'.trim();
      if (!text.startsWith('{') && !text.startsWith('[')) {
        continue;
      }
      try {
        final decoded = jsonDecode(text);
        final item = decoded is List ? decoded.firstOrNull : decoded;
        if (item is Map<String, dynamic>) {
          return item;
        }
      } catch (_) {
        // Legacy records may store plain text in these fields.
      }
    }
    return <String, dynamic>{};
  }
}

class _QuestionBankHeader extends StatelessWidget {
  const _QuestionBankHeader();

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
                  '智能题库',
                  style: TextStyle(
                    color: MobileColors.text,
                    fontSize: 28,
                    fontWeight: FontWeight.w900,
                    height: 1.1,
                  ),
                ),
                SizedBox(height: 8),
                Text(
                  '和网页端我的题库同步，支持搜索、分类筛选和查看参考答案。',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: MobileColors.textMuted,
                    fontSize: 13,
                    height: 1.32,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Image.asset(
            'assets/images/我的题库.png',
            width: 120,
            height: 100,
            fit: BoxFit.contain,
          ),
        ],
      ),
    );
  }
}

class _SearchBar extends StatelessWidget {
  const _SearchBar({required this.controller, required this.onSubmitted});

  final TextEditingController controller;
  final ValueChanged<String> onSubmitted;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 48,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: MobileColors.border),
      ),
      child: Row(
        children: <Widget>[
          const Icon(Icons.search_rounded, color: MobileColors.textMuted),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: controller,
              onSubmitted: onSubmitted,
              textInputAction: TextInputAction.search,
              decoration: const InputDecoration(
                isCollapsed: true,
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding: EdgeInsets.zero,
                hintText: '搜索题目关键词',
              ),
              style: const TextStyle(fontSize: 14, color: MobileColors.text),
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterTabs extends StatelessWidget {
  const _FilterTabs({
    required this.category,
    required this.difficulty,
    required this.onCategoryChanged,
    required this.onDifficultyChanged,
  });

  final String category;
  final String difficulty;
  final ValueChanged<String> onCategoryChanged;
  final ValueChanged<String> onDifficultyChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        _SegmentRow(
          value: category,
          options: const <_Option>[
            _Option('', '全部'),
            _Option('frontend', '前端'),
            _Option('backend', '后端'),
            _Option('algorithm', '算法'),
            _Option('system_design', '系统设计'),
            _Option('database', '数据库'),
            _Option('network', '网络'),
            _Option('behavioral', '行为面试'),
            _Option('project', '项目经历'),
          ],
          onChanged: onCategoryChanged,
        ),
        const SizedBox(height: 6),
        _SegmentRow(
          value: difficulty,
          options: const <_Option>[
            _Option('', '全部难度'),
            _Option('easy', '基础'),
            _Option('medium', '进阶'),
            _Option('hard', '困难'),
          ],
          onChanged: onDifficultyChanged,
        ),
      ],
    );
  }
}

class _Option {
  const _Option(this.value, this.label);

  final String value;
  final String label;
}

class _SegmentRow extends StatelessWidget {
  const _SegmentRow({
    required this.value,
    required this.options,
    required this.onChanged,
  });

  final String value;
  final List<_Option> options;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: options.map((option) {
          final selected = option.value == value;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              selected: selected,
              showCheckmark: false,
              label: Text(option.label),
              labelStyle: TextStyle(
                color: selected ? Colors.white : MobileColors.textMuted,
                fontSize: 13,
                fontWeight: FontWeight.w800,
              ),
              backgroundColor: Colors.white.withValues(alpha: 0.92),
              selectedColor: MobileColors.primary,
              side: BorderSide(
                color: selected ? MobileColors.primary : MobileColors.border,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(13),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
              onSelected: (_) => onChanged(option.value),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _QuestionCard extends StatelessWidget {
  const _QuestionCard({
    required this.index,
    required this.item,
    required this.onTap,
  });

  final int index;
  final _QuestionItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tags = item.tags.isEmpty
        ? <String>[_categoryLabel(item.category)]
        : item.tags.take(3).toList();

    return AppSurfaceCard(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(16, 15, 14, 15),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Container(
              width: 42,
              height: 42,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: MobileColors.primary.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(13),
              ),
              child: Text(
                index.toString().padLeft(2, '0'),
                style: const TextStyle(
                  color: MobileColors.primary,
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    item.question,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: MobileColors.text,
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                      height: 1.32,
                    ),
                  ),
                  const SizedBox(height: 9),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: <Widget>[
                        _TagPill(label: _difficultyLabel(item.difficulty)),
                        const SizedBox(width: 6),
                        for (final tag in tags) ...<Widget>[
                          _TagPill(label: tag),
                          const SizedBox(width: 6),
                        ],
                      ],
                    ),
                  ),
                  if (item.answer.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 9),
                    Text(
                      item.answer,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: MobileColors.textMuted,
                        fontSize: 13,
                        height: 1.42,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            const Icon(
              Icons.chevron_right_rounded,
              color: MobileColors.textMuted,
              size: 24,
            ),
          ],
        ),
      ),
    );
  }
}

class _TagPill extends StatelessWidget {
  const _TagPill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFFF4F7FC),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: MobileColors.textMuted,
          fontSize: 10,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _QuestionDetailSheet extends StatelessWidget {
  const _QuestionDetailSheet({required this.item});

  final _QuestionItem item;

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.72,
      minChildSize: 0.45,
      maxChildSize: 0.92,
      builder: (context, controller) {
        return Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: ListView(
            controller: controller,
            padding: const EdgeInsets.fromLTRB(22, 16, 22, 28),
            children: <Widget>[
              Center(
                child: Container(
                  width: 56,
                  height: 5,
                  decoration: BoxDecoration(
                    color: const Color(0xFFDDE7F5),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 22),
              Text(
                item.question,
                style: const TextStyle(
                  color: MobileColors.text,
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  height: 1.38,
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: <Widget>[
                  _TagPill(label: _categoryLabel(item.category)),
                  const SizedBox(width: 8),
                  _TagPill(label: _difficultyLabel(item.difficulty)),
                ],
              ),
              const SizedBox(height: 22),
              const Text(
                '参考答案',
                style: TextStyle(
                  color: MobileColors.text,
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                item.answer.isEmpty ? '暂无参考答案' : item.answer,
                style: const TextStyle(
                  color: MobileColors.textMuted,
                  fontSize: 14,
                  height: 1.65,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.text, required this.onRetry});

  final String text;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return AppSurfaceCard(
      margin: const EdgeInsets.only(top: 20),
      child: Column(
        children: <Widget>[
          const Icon(
            Icons.article_outlined,
            color: MobileColors.primary,
            size: 38,
          ),
          const SizedBox(height: 12),
          Text(
            text,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: MobileColors.textMuted,
              fontSize: 14,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 14),
          TextButton(onPressed: onRetry, child: const Text('重新加载')),
        ],
      ),
    );
  }
}

String _difficultyLabel(String value) {
  return switch (value) {
    'easy' => '基础',
    'medium' => '进阶',
    'hard' => '困难',
    _ => value.isEmpty ? '进阶' : value,
  };
}

String _categoryLabel(String value) {
  return switch (value) {
    'general' => '综合',
    'frontend' => '前端',
    'backend' => '后端',
    'algorithm' => '算法',
    'system_design' => '系统设计',
    'database' => '数据库',
    'network' => '网络',
    'behavioral' => '行为面试',
    'project' => '项目经历',
    _ => value.isEmpty ? '未分类' : value,
  };
}
