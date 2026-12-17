import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_garbage_management/citizen/chatbot/chatbot_screen.dart';
import 'package:smart_garbage_management/citizen/quiz/quiz_models.dart';
import 'package:smart_garbage_management/citizen/quiz/quiz_screen.dart';
import 'package:smart_garbage_management/core/constants.dart';
import 'package:smart_garbage_management/shared/api/complaint_api.dart';
import 'package:smart_garbage_management/shared/models/verification_model.dart';

void main() {
  group('Production API Configuration', () {
    test('AppConstants.apiBaseUrl defaults to live Render HTTPS backend', () {
      expect(
        AppConstants.apiBaseUrl,
        'https://janswachh-smart-garbage-management-system.onrender.com',
      );
      expect(AppConstants.apiBaseUrl.startsWith('https://'), isTrue);
      expect(AppConstants.apiBaseUrl.endsWith('/'), isFalse);
      expect('${AppConstants.apiBaseUrl}${AppConstants.loginEndpoint}',
          'https://janswachh-smart-garbage-management-system.onrender.com/api/auth/login');
      expect('${AppConstants.apiBaseUrl}${AppConstants.gvpEndpoint}',
          'https://janswachh-smart-garbage-management-system.onrender.com/api/gvp');
    });
  });

  group('AI Models & Serialization', () {
    test('VerificationModel parses structured Gemini verification fields', () {
      final model = VerificationModel.fromJson({
        '_id': 'ver123',
        'complaintId': 'comp456',
        'workerId': 'work789',
        'beforeImageUrl': 'https://res.cloudinary.com/demo/before.jpg',
        'afterImageUrl': 'https://res.cloudinary.com/demo/after.jpg',
        'aiResult': 'pass',
        'status': 'verified',
        'estimatedReductionPercentage': 85,
        'imagesComparable': true,
        'beforeAnalysis': 'Significant garbage visible',
        'afterAnalysis': 'Most visible garbage removed',
        'explanation': 'Most visible garbage appears to have been removed.',
        'needsManualReview': false,
        'confidence': 0.90,
        'garbageBefore': 4,
        'garbageAfter': 1,
        'verified': true,
        'remarks': 'Most visible garbage appears to have been removed.',
        'createdAt': '2026-12-08T10:00:00.000Z',
      });

      expect(model.status, 'verified');
      expect(model.estimatedReductionPercentage, 85);
      expect(model.imagesComparable, isTrue);
      expect(model.beforeAnalysis, 'Significant garbage visible');
      expect(model.afterAnalysis, 'Most visible garbage removed');
      expect(model.needsManualReview, isFalse);
      expect(model.confidence, 0.90);
      expect(model.verified, isTrue);
    });

    test('GarbageAnalysisResult parses real analysis and unclear state', () {
      final result = GarbageAnalysisResult.fromJson({
        'waste_identified': true,
        'garbage_type': 'Plastic bottles and wrappers',
        'category': 'Recyclables',
        'cleanliness_assessment': 'Moderate litter accumulation near curb',
        'severity': 'Medium',
        'suggested_action': 'Collect and route to dry recycling facility',
        'confidence': 0.87,
        'unclear': false,
        'model_used': 'gemini-3.5-flash-lite',
      });

      expect(result.wasteIdentified, isTrue);
      expect(result.category, 'Recyclables');
      expect(result.severity, 'Medium');
      expect(result.unclear, isFalse);
      expect(result.toJson()['garbage_type'], 'Plastic bottles and wrappers');
    });

    test('QuizQuestionModel & QuizAttemptModel parse properly', () {
      final q = QuizQuestionModel.fromJson({
        'id': 1,
        'question': 'Which bin is for vegetable peels?',
        'options': ['Green Wet Bin', 'Blue Dry Bin', 'Red Hazardous', 'E-Waste'],
        'correct_index': 0,
        'explanation': 'Vegetable peels are biodegradable organic waste.',
        'difficulty': 'easy',
      });
      expect(q.options.length, 4);
      expect(q.correctIndex, 0);

      final attempt = QuizAttemptModel.fromJson({
        'attemptId': 'att1',
        'difficulty': 'easy',
        'topic': 'Smart Waste Management',
        'totalQuestions': 5,
        'correctAnswers': 4,
        'scorePercentage': 80,
        'results': [],
        'createdAt': '2026-12-08T10:00:00.000Z',
      });
      expect(attempt.scorePercentage, 80.0);
      expect(attempt.correctAnswers, 4);
    });
  });

  group('AI Flutter Screens Smoke Tests', () {
    testWidgets('ChatbotScreen renders welcome message and input field', (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(home: ChatbotScreen()),
        ),
      );
      expect(find.text('AI Assistant'), findsOneWidget);
      expect(find.text('GEMINI AI'), findsOneWidget);
      expect(find.textContaining('JANSwachh AI Assistant'), findsOneWidget);
      expect(find.byType(TextFormField), findsOneWidget);
    });

    testWidgets('QuizScreen renders difficulty options and start button', (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(home: QuizScreen()),
        ),
      );
      expect(find.text('AI Eco Quiz'), findsOneWidget);
      expect(find.text('Easy'), findsOneWidget);
      expect(find.text('Medium'), findsOneWidget);
      expect(find.text('Hard'), findsOneWidget);
      expect(find.text('Start AI Quiz (5 Questions)'), findsOneWidget);
    });
  });
}
