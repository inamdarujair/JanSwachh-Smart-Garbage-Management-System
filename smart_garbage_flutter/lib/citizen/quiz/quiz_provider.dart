import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/api_client.dart';
import '../../core/auth_provider.dart';
import 'quiz_models.dart';

class QuizState {
  final String difficulty;
  final String topic;
  final List<QuizQuestionModel> questions;
  final Map<int, int> selectedAnswers;
  final QuizAttemptModel? submittedAttempt;
  final List<QuizAttemptModel> history;
  final bool isLoading;
  final bool isSubmitting;
  final bool isLoadingHistory;
  final String modelUsed;
  final String? error;

  QuizState({
    this.difficulty = 'medium',
    this.topic = 'Smart Waste Management',
    this.questions = const [],
    this.selectedAnswers = const {},
    this.submittedAttempt,
    this.history = const [],
    this.isLoading = false,
    this.isSubmitting = false,
    this.isLoadingHistory = false,
    this.modelUsed = '',
    this.error,
  });

  QuizState copyWith({
    String? difficulty,
    String? topic,
    List<QuizQuestionModel>? questions,
    Map<int, int>? selectedAnswers,
    QuizAttemptModel? submittedAttempt,
    bool clearSubmittedAttempt = false,
    List<QuizAttemptModel>? history,
    bool? isLoading,
    bool? isSubmitting,
    bool? isLoadingHistory,
    String? modelUsed,
    String? error,
    bool clearError = false,
  }) {
    return QuizState(
      difficulty: difficulty ?? this.difficulty,
      topic: topic ?? this.topic,
      questions: questions ?? this.questions,
      selectedAnswers: selectedAnswers ?? this.selectedAnswers,
      submittedAttempt: clearSubmittedAttempt ? null : (submittedAttempt ?? this.submittedAttempt),
      history: history ?? this.history,
      isLoading: isLoading ?? this.isLoading,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      isLoadingHistory: isLoadingHistory ?? this.isLoadingHistory,
      modelUsed: modelUsed ?? this.modelUsed,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class QuizNotifier extends StateNotifier<QuizState> {
  final Ref _ref;

  QuizNotifier(this._ref) : super(QuizState()) {
    fetchHistory();
  }

  void setDifficulty(String difficulty) {
    state = state.copyWith(difficulty: difficulty, clearError: true);
  }

  void setTopic(String topic) {
    state = state.copyWith(topic: topic, clearError: true);
  }

  void selectAnswer(int questionIndex, int optionIndex) {
    final next = Map<int, int>.from(state.selectedAnswers);
    next[questionIndex] = optionIndex;
    state = state.copyWith(selectedAnswers: next);
  }

  void resetQuiz() {
    state = state.copyWith(
      questions: [],
      selectedAnswers: {},
      clearSubmittedAttempt: true,
      clearError: true,
    );
  }

  Future<void> generateQuiz({int count = 5}) async {
    state = state.copyWith(
      isLoading: true,
      clearError: true,
      clearSubmittedAttempt: true,
      selectedAnswers: {},
    );

    try {
      final dio = _ref.read(apiClientProvider);
      final response = await dio.get(
        '/api/quiz',
        queryParameters: {
          'difficulty': state.difficulty,
          'topic': state.topic,
          'count': count,
        },
        options: Options(receiveTimeout: const Duration(seconds: 60)),
      );

      final data = response.data['data'] as Map<String, dynamic>?;
      final rawQuestions = data?['questions'] as List? ?? [];
      final questions = rawQuestions
          .map((e) => QuizQuestionModel.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();

      if (questions.isEmpty) {
        throw Exception('No quiz questions were generated. Please try again.');
      }

      state = state.copyWith(
        questions: questions,
        modelUsed: data?['model_used']?.toString() ?? '',
        isLoading: false,
      );
    } on DioException catch (e) {
      final statusCode = e.response?.statusCode ?? 0;
      final serverErr = e.response?.data is Map ? e.response?.data['error']?.toString() : null;
      final msg = (statusCode == 404 || statusCode == 502 || statusCode == 503)
          ? 'AI Quiz is currently unavailable because the AI service is not deployed on the backend yet.'
          : (serverErr ?? 'Unable to connect to the JANSwachh server. Please check your internet connection.');
      state = state.copyWith(isLoading: false, error: msg);
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: e.toString().replaceAll('Exception: ', ''),
      );
    }
  }

  Future<void> submitQuiz() async {
    if (state.questions.isEmpty) return;

    state = state.copyWith(isSubmitting: true, clearError: true);
    try {
      final dio = _ref.read(apiClientProvider);
      final answers = List<int>.generate(
        state.questions.length,
        (i) => state.selectedAnswers[i] ?? -1,
      );

      final response = await dio.post(
        '/api/quiz/submit',
        data: {
          'difficulty': state.difficulty,
          'topic': state.topic,
          'modelUsed': state.modelUsed,
          'questions': state.questions.map((q) => q.toJson()).toList(),
          'answers': answers,
        },
      );

      final attempt = QuizAttemptModel.fromJson(
        Map<String, dynamic>.from(response.data['data'] as Map),
      );
      state = state.copyWith(
        submittedAttempt: attempt,
        isSubmitting: false,
      );
      await fetchHistory();
    } on DioException catch (e) {
      final msg = e.response?.data is Map
          ? (e.response?.data['error']?.toString() ?? 'Failed to submit quiz.')
          : 'Failed to submit quiz.';
      state = state.copyWith(isSubmitting: false, error: msg);
    } catch (e) {
      state = state.copyWith(
        isSubmitting: false,
        error: e.toString().replaceAll('Exception: ', ''),
      );
    }
  }

  Future<void> fetchHistory() async {
    final authState = _ref.read(authProvider);
    if (!authState.isAuthenticated) {
      if (mounted) state = state.copyWith(isLoadingHistory: false);
      return;
    }
    state = state.copyWith(isLoadingHistory: true);
    try {
      final dio = _ref.read(apiClientProvider);
      final response = await dio.get('/api/quiz/history');
      final list = (response.data['data'] as List? ?? [])
          .map((e) => QuizAttemptModel.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
      if (mounted) state = state.copyWith(history: list, isLoadingHistory: false);
    } catch (_) {
      if (mounted) state = state.copyWith(isLoadingHistory: false);
    }
  }
}

final quizProvider = StateNotifierProvider<QuizNotifier, QuizState>((ref) {
  return QuizNotifier(ref);
});
