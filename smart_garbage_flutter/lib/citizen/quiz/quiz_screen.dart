import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme.dart';
import '../../shared/components/app_card.dart';
import '../../shared/components/buttons.dart';
import '../../shared/components/section_header.dart';
import 'quiz_models.dart';
import 'quiz_provider.dart';

class QuizScreen extends ConsumerWidget {
  const QuizScreen({super.key});

  static const List<String> _difficulties = ['easy', 'medium', 'hard'];
  static const List<String> _topics = [
    'Smart Waste Management',
    'Waste Segregation & Recycling',
    'Composting & Organic Waste',
    'Hazardous & E-Waste Disposal',
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final quizState = ref.watch(quizProvider);
    final notifier = ref.read(quizProvider.notifier);

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        title: const Text('AI Eco Quiz', style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: AppTheme.surface,
        elevation: 0,
        actions: [
          if (quizState.questions.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.refresh_rounded),
              tooltip: 'New Quiz Setup',
              onPressed: quizState.isLoading || quizState.isSubmitting ? null : notifier.resetQuiz,
            ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (quizState.error != null) ...[
              AppCard(
                color: AppTheme.error.withValues(alpha: 0.08),
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    const Icon(Icons.error_outline_rounded, color: AppTheme.error),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        quizState.error!,
                        style: const TextStyle(color: AppTheme.error, fontSize: 13, fontWeight: FontWeight.w500),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],
            if (quizState.isLoading)
              const AppCard(
                padding: EdgeInsets.all(28),
                child: Column(
                  children: [
                    CircularProgressIndicator(),
                    SizedBox(height: 14),
                    Text('Generating AI Quiz with Gemini...', style: TextStyle(fontWeight: FontWeight.bold)),
                    SizedBox(height: 4),
                    Text('Creating fresh waste management questions for you', style: TextStyle(fontSize: 12, color: Colors.grey)),
                  ],
                ),
              )
            else if (quizState.submittedAttempt != null)
              _buildResultView(context, quizState.submittedAttempt!, notifier)
            else if (quizState.questions.isNotEmpty)
              _buildQuestionsView(context, quizState, notifier)
            else
              _buildSetupView(context, quizState, notifier),

            if (quizState.history.isNotEmpty && quizState.questions.isEmpty && !quizState.isLoading) ...[
              const SizedBox(height: 28),
              const SectionHeader(title: 'Recent Quiz Attempts', subtitle: 'Saved in your JANSwachh profile'),
              const SizedBox(height: 12),
              ...quizState.history.take(5).map((attempt) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: AppCard(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          CircleAvatar(
                            backgroundColor: AppTheme.primary.withValues(alpha: 0.1),
                            child: Text(
                              '${attempt.scorePercentage.round()}%',
                              style: const TextStyle(
                                color: AppTheme.primary,
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(attempt.topic, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                                const SizedBox(height: 2),
                                Text(
                                  '${attempt.correctAnswers}/${attempt.totalQuestions} correct • ${attempt.difficulty.toUpperCase()}',
                                  style: TextStyle(fontSize: 12, color: AppTheme.onSurface.withValues(alpha: 0.7)),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            '${attempt.createdAt.day}/${attempt.createdAt.month}',
                            style: const TextStyle(fontSize: 11, color: Colors.grey),
                          ),
                        ],
                      ),
                    ),
                  )),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildSetupView(BuildContext context, QuizState state, QuizNotifier notifier) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader(
          title: 'Test Your Eco Knowledge',
          subtitle: 'Questions are dynamically generated by Google Gemini AI',
        ),
        const SizedBox(height: 16),
        AppCard(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Select Difficulty', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                children: _difficulties.map((diff) {
                  final selected = state.difficulty == diff;
                  return ChoiceChip(
                    label: Text(diff[0].toUpperCase() + diff.substring(1)),
                    selected: selected,
                    onSelected: (_) => notifier.setDifficulty(diff),
                    selectedColor: AppTheme.primary.withValues(alpha: 0.2),
                  );
                }).toList(),
              ),
              const SizedBox(height: 18),
              const Text('Select Topic', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: _topics.contains(state.topic) ? state.topic : _topics.first,
                decoration: InputDecoration(
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                ),
                items: _topics.map((t) => DropdownMenuItem(value: t, child: Text(t, style: const TextStyle(fontSize: 13)))).toList(),
                onChanged: (val) {
                  if (val != null) notifier.setTopic(val);
                },
              ),
              const SizedBox(height: 20),
              PrimaryButton(
                text: 'Start AI Quiz (5 Questions)',
                icon: Icons.quiz_rounded,
                onPressed: () => notifier.generateQuiz(count: 5),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildQuestionsView(BuildContext context, QuizState state, QuizNotifier notifier) {
    final answeredCount = state.selectedAnswers.length;
    final totalCount = state.questions.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          title: 'Quiz (${state.difficulty.toUpperCase()})',
          subtitle: 'Answered $answeredCount of $totalCount • ${state.topic}',
        ),
        const SizedBox(height: 14),
        ...List.generate(state.questions.length, (qIdx) {
          final q = state.questions[qIdx];
          final selected = state.selectedAnswers[qIdx];
          return Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: AppCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Q${qIdx + 1}. ${q.question}',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                  const SizedBox(height: 10),
                  ...List.generate(q.options.length, (optIdx) {
                    return RadioListTile<int>(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      value: optIdx,
                      groupValue: selected,
                      activeColor: AppTheme.primary,
                      title: Text(q.options[optIdx], style: const TextStyle(fontSize: 13)),
                      onChanged: (val) {
                        if (val != null) notifier.selectAnswer(qIdx, val);
                      },
                    );
                  }),
                ],
              ),
            ),
          );
        }),
        PrimaryButton(
          text: state.isSubmitting ? 'Evaluating...' : 'Submit Answers',
          icon: Icons.check_circle_outline_rounded,
          isLoading: state.isSubmitting,
          onPressed: answeredCount == totalCount && !state.isSubmitting ? notifier.submitQuiz : null,
        ),
        if (answeredCount < totalCount)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text(
              'Please answer all questions before submitting.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ),
      ],
    );
  }

  Widget _buildResultView(BuildContext context, QuizAttemptModel attempt, QuizNotifier notifier) {
    final passed = attempt.scorePercentage >= 60;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppCard(
          padding: const EdgeInsets.all(20),
          color: (passed ? AppTheme.success : AppTheme.warning).withValues(alpha: 0.08),
          child: Column(
            children: [
              Icon(
                passed ? Icons.emoji_events_rounded : Icons.school_rounded,
                size: 44,
                color: passed ? AppTheme.success : AppTheme.warning,
              ),
              const SizedBox(height: 8),
              Text(
                'Score: ${attempt.correctAnswers} / ${attempt.totalQuestions} (${attempt.scorePercentage.toStringAsFixed(0)}%)',
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 4),
              Text(
                'Difficulty: ${attempt.difficulty.toUpperCase()} • ${attempt.topic}',
                style: TextStyle(fontSize: 12, color: AppTheme.onSurface.withValues(alpha: 0.7)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        ...List.generate(attempt.results.length, (i) {
          final r = attempt.results[i];
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: AppCard(
              padding: const EdgeInsets.all(14),
              borderSide: BorderSide(color: r.isCorrect ? AppTheme.success : AppTheme.error, width: 1),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        r.isCorrect ? Icons.check_circle_rounded : Icons.cancel_rounded,
                        color: r.isCorrect ? AppTheme.success : AppTheme.error,
                        size: 18,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Q${i + 1}. ${r.question}',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  if (r.selectedIndex >= 0 && r.selectedIndex < r.options.length)
                    Text(
                      'Your answer: ${r.options[r.selectedIndex]}',
                      style: TextStyle(
                        fontSize: 12,
                        color: r.isCorrect ? AppTheme.success : AppTheme.error,
                      ),
                    ),
                  if (!r.isCorrect && r.correctIndex >= 0 && r.correctIndex < r.options.length)
                    Text(
                      'Correct answer: ${r.options[r.correctIndex]}',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppTheme.success),
                    ),
                  if (r.explanation.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      r.explanation,
                      style: TextStyle(fontSize: 12, fontStyle: FontStyle.italic, color: AppTheme.onSurface.withValues(alpha: 0.8)),
                    ),
                  ],
                ],
              ),
            ),
          );
        }),
        const SizedBox(height: 8),
        PrimaryButton(
          text: 'Take Another AI Quiz',
          icon: Icons.replay_rounded,
          onPressed: notifier.resetQuiz,
        ),
      ],
    );
  }
}
