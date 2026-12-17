const QuizAttempt = require('../models/QuizAttempt');
const { getFromAi, formatAiError } = require('../config/aiClient');

const ALLOWED_DIFFICULTIES = new Set(['easy', 'medium', 'hard']);

// @desc    Generate AI quiz questions via Gemini
// @route   GET /api/quiz  and  POST /api/quiz/generate
// @access  Private
const generateQuiz = async (req, res) => {
  try {
    const rawDiff = String(req.query.difficulty || req.body?.difficulty || 'medium').toLowerCase();
    const difficulty = ALLOWED_DIFFICULTIES.has(rawDiff) ? rawDiff : 'medium';
    const topic = (req.query.topic || req.body?.topic || '').toString().trim() || undefined;
    const rawCount = parseInt(req.query.count || req.body?.count || '5', 10);
    const count = Number.isFinite(rawCount) ? Math.max(3, Math.min(10, rawCount)) : 5;

    const aiData = await getFromAi('/ai/quiz', { difficulty, topic, count }, 45000);

    res.status(200).json({
      success: true,
      data: aiData,
    });
  } catch (error) {
    const { status, message } = formatAiError(error, 'Failed to generate AI quiz');
    console.error('AI Quiz Generation Error:', message);
    res.status(status).json({ success: false, error: message });
  }
};

// @desc    Evaluate submitted quiz answers and persist QuizAttempt in MongoDB
// @route   POST /api/quiz/submit
// @access  Private
const submitQuiz = async (req, res, next) => {
  try {
    const { questions, answers, difficulty, topic, modelUsed } = req.body;

    if (!Array.isArray(questions) || questions.length === 0) {
      return res.status(400).json({ success: false, error: 'Questions are required for quiz submission.' });
    }
    if (!Array.isArray(answers) || answers.length !== questions.length) {
      return res.status(400).json({ success: false, error: 'Answers count must match questions count.' });
    }

    const cleanDiff = ALLOWED_DIFFICULTIES.has(String(difficulty || '').toLowerCase())
      ? String(difficulty).toLowerCase()
      : 'medium';

    let correctAnswers = 0;
    const results = questions.map((q, idx) => {
      const selectedIndex = Number.isInteger(answers[idx]) ? answers[idx] : parseInt(answers[idx], 10);
      const correctIndex = Number.isInteger(q.correct_index) ? q.correct_index : parseInt(q.correct_index, 10);
      const safeSelected = Number.isFinite(selectedIndex) ? selectedIndex : -1;
      const safeCorrect = Number.isFinite(correctIndex) ? correctIndex : 0;
      const isCorrect = safeSelected === safeCorrect;
      if (isCorrect) correctAnswers += 1;

      return {
        question: String(q.question || ''),
        options: Array.isArray(q.options) ? q.options.map(String) : [],
        selectedIndex: safeSelected,
        correctIndex: safeCorrect,
        isCorrect,
        explanation: String(q.explanation || ''),
      };
    });

    const totalQuestions = questions.length;
    const scorePercentage = Math.round((correctAnswers / totalQuestions) * 1000) / 10;

    const attempt = await QuizAttempt.create({
      userId: req.user.id,
      difficulty: cleanDiff,
      topic: (topic || 'Smart Waste Management').toString().slice(0, 120),
      totalQuestions,
      correctAnswers,
      scorePercentage,
      modelUsed: (modelUsed || '').toString(),
      results,
    });

    res.status(201).json({
      success: true,
      data: {
        attemptId: attempt._id,
        difficulty: attempt.difficulty,
        topic: attempt.topic,
        totalQuestions,
        correctAnswers,
        scorePercentage,
        results,
        createdAt: attempt.createdAt,
      },
    });
  } catch (error) {
    next(error);
  }
};

// @desc    Get authenticated user's quiz history
// @route   GET /api/quiz/history
// @access  Private
const getQuizHistory = async (req, res, next) => {
  try {
    const attempts = await QuizAttempt.find({ userId: req.user.id })
      .sort({ createdAt: -1 })
      .limit(20)
      .lean();

    res.status(200).json({
      success: true,
      count: attempts.length,
      data: attempts,
    });
  } catch (error) {
    next(error);
  }
};

module.exports = {
  generateQuiz,
  submitQuiz,
  getQuizHistory,
};
