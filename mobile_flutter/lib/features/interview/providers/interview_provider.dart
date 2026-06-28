import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/services/interview_service.dart';
import '../../../core/services/recording_service.dart';
import '../models/interview_models.dart';

class InterviewProvider extends ChangeNotifier {
  final InterviewService _interviewService = InterviewService();
  final RecordingService _recordingService = RecordingService();

  bool _isLoading = false;
  bool _isSubmitting = false;
  String? _errorMessage;
  List<InterviewSession> _recentSessions = const <InterviewSession>[];
  List<InterviewSession> _historySessions = const <InterviewSession>[];
  int _historyTotal = 0;
  int _historyPage = 1;
  final int _historyPageSize = 20;
  InterviewSessionDetail? _currentSession;
  InterviewReport? _currentReport;
  int? _boundUserId;
  int _bindRevision = 0;

  bool get isLoading => _isLoading;
  bool get isSubmitting => _isSubmitting;
  String? get errorMessage => _errorMessage;
  List<InterviewSession> get recentSessions => _recentSessions;
  List<InterviewSession> get historySessions => _historySessions;
  int get historyTotal => _historyTotal;
  int get historyPage => _historyPage;
  int get historyPageSize => _historyPageSize;
  bool get hasMoreHistory => _historySessions.length < _historyTotal;
  InterviewSessionDetail? get currentSession => _currentSession;
  InterviewReport? get currentReport => _currentReport;

  int get completedInterviewCount =>
      _historySessions.where(_isCompletedSession).length;

  double get averageScore {
    final completed = _historySessions
        .where(_isCompletedSession)
        .map((session) => session.totalScore!)
        .toList();
    if (completed.isEmpty) {
      return 0;
    }
    final total = completed.fold<double>(0, (sum, value) => sum + value);
    return total / completed.length;
  }

  double get bestScore {
    final completed = _historySessions
        .where(_isCompletedSession)
        .map((session) => session.totalScore!)
        .toList();
    if (completed.isEmpty) {
      return 0;
    }
    completed.sort();
    return completed.last;
  }

  void bindUser(int? userId) {
    if (_boundUserId == userId) {
      return;
    }
    _boundUserId = userId;
    _bindRevision++;
    _isLoading = false;
    _isSubmitting = false;
    _errorMessage = null;
    _recentSessions = const <InterviewSession>[];
    _historySessions = const <InterviewSession>[];
    _historyTotal = 0;
    _historyPage = 1;
    _currentSession = null;
    _currentReport = null;
    scheduleMicrotask(notifyListeners);
  }

  bool _isCompletedSession(InterviewSession session) {
    return session.totalScore != null &&
        (session.status == 'finished' || session.status == 'completed');
  }

  Future<void> loadRecentSessions() async {
    final revision = _bindRevision;
    _setLoading(true);
    try {
      final page = await _interviewService.fetchSessions(page: 1, pageSize: 5);
      if (_isStale(revision)) {
        return;
      }
      _recentSessions = page.items;
      _errorMessage = null;
    } catch (error) {
      if (_isStale(revision)) {
        return;
      }
      _errorMessage = error.toString();
    } finally {
      if (!_isStale(revision)) {
        _setLoading(false);
      }
    }
  }

  Future<void> loadHistory({bool append = false}) async {
    final revision = _bindRevision;
    _setLoading(true);
    try {
      final nextPage = append ? _historyPage + 1 : 1;
      final page = await _interviewService.fetchSessions(
        page: nextPage,
        pageSize: _historyPageSize,
      );
      if (_isStale(revision)) {
        return;
      }
      _historyPage = nextPage;
      _historyTotal = page.total;
      if (append) {
        _historySessions = <InterviewSession>[
          ..._historySessions,
          ...page.items,
        ];
      } else {
        _historySessions = page.items;
      }
      _recentSessions = _historySessions.take(5).toList();
      _errorMessage = null;
    } catch (error) {
      if (_isStale(revision)) {
        return;
      }
      _errorMessage = error.toString();
    } finally {
      if (!_isStale(revision)) {
        _setLoading(false);
      }
    }
  }

  Future<InterviewSessionDetail> createAndStartSession({
    required String targetPosition,
    required String interviewType,
    required String difficulty,
    required int questionCount,
    required String answerMode,
    bool useProfile = false,
  }) async {
    _setSubmitting(true);
    try {
      final created = await _interviewService.createSession(
        targetPosition: targetPosition,
        interviewType: interviewType,
        difficulty: difficulty,
        questionCount: questionCount,
        answerMode: answerMode,
        useProfile: useProfile,
      );
      final detail = await _interviewService.startSession(created.id);
      _currentSession = detail;
      _historySessions = <InterviewSession>[detail, ..._historySessions]
          .fold<List<InterviewSession>>(<InterviewSession>[], (items, item) {
            if (!items.any((existing) => existing.id == item.id)) {
              items.add(item);
            }
            return items;
          });
      _recentSessions = _historySessions.take(5).toList();
      _historyTotal = _historyTotal + 1;
      _errorMessage = null;
      notifyListeners();
      return detail;
    } finally {
      _setSubmitting(false);
    }
  }

  Future<InterviewSessionDetail> ensureSessionLoaded(int sessionId) async {
    _setLoading(true);
    try {
      final session = await _interviewService.fetchSession(sessionId);
      if (session.status == 'pending') {
        _currentSession = await _interviewService.startSession(sessionId);
      } else {
        _currentSession = session;
      }
      notifyListeners();
      return _currentSession!;
    } finally {
      _setLoading(false);
    }
  }

  Future<InterviewSessionDetail> submitTextAnswer({
    required int sessionId,
    required String answerText,
    required int durationSeconds,
  }) async {
    _setSubmitting(true);
    try {
      _currentSession = await _interviewService.submitAnswer(
        sessionId: sessionId,
        answerText: answerText,
        answerDurationSeconds: durationSeconds,
      );
      notifyListeners();
      return _currentSession!;
    } finally {
      _setSubmitting(false);
    }
  }

  Future<InterviewSessionDetail> submitVoiceAnswer({
    required int sessionId,
    required String filePath,
    required int durationSeconds,
  }) async {
    _setSubmitting(true);
    try {
      final uploaded = await _recordingService.uploadAndWait(
        filePath: filePath,
        durationSeconds: durationSeconds,
      );
      _currentSession = await _interviewService.submitAnswer(
        sessionId: sessionId,
        answerText: uploaded.transcript.isNotEmpty ? uploaded.transcript : null,
        answerAudioUrl: uploaded.remoteAudioUrl,
        answerDurationSeconds: durationSeconds,
        recordingId: uploaded.recordingId,
      );
      notifyListeners();
      return _currentSession!;
    } finally {
      _setSubmitting(false);
    }
  }

  Future<InterviewReport> finishSession(int sessionId) async {
    _setSubmitting(true);
    try {
      _currentReport = await _interviewService.finishSession(sessionId);
      if (_currentSession != null && _currentSession!.id == sessionId) {
        _currentSession = await _interviewService.fetchSession(sessionId);
      }
      notifyListeners();
      return _currentReport!;
    } finally {
      _setSubmitting(false);
    }
  }

  Future<InterviewReport> loadReport(int sessionId) async {
    _setLoading(true);
    try {
      if (_currentReport?.sessionId == sessionId) {
        return _currentReport!;
      }

      _currentReport = null;
      final cachedReport = _reportFromCachedSession(sessionId);
      if (cachedReport != null) {
        _currentReport = cachedReport;
        notifyListeners();
        return _currentReport!;
      }

      _currentReport = await _interviewService.fetchReport(sessionId);
      notifyListeners();
      return _currentReport!;
    } finally {
      _setLoading(false);
    }
  }

  InterviewReport? _reportFromCachedSession(int sessionId) {
    final candidates = <InterviewSession>[
      ..._historySessions,
      ..._recentSessions,
      ?_currentSession,
    ];

    for (final session in candidates) {
      if (session.id != sessionId || session.report == null) {
        continue;
      }

      return InterviewReport.fromJson(<String, dynamic>{
        ...session.report!,
        'session_id': session.id,
        if (session.totalScore != null) 'total_score': session.totalScore,
      });
    }

    return null;
  }

  void clearCurrent() {
    _currentSession = null;
    _currentReport = null;
    notifyListeners();
  }

  void _setLoading(bool value) {
    _isLoading = value;
    notifyListeners();
  }

  void _setSubmitting(bool value) {
    _isSubmitting = value;
    notifyListeners();
  }

  bool _isStale(int revision) => revision != _bindRevision;
}
