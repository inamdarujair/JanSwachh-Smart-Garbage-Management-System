const express = require('express');
const router = express.Router();
const { protect } = require('../middleware/auth');
const { generateQuiz, submitQuiz, getQuizHistory } = require('../controllers/quizController');

router.use(protect);

router.get('/', generateQuiz);
router.post('/generate', generateQuiz);
router.post('/submit', submitQuiz);
router.get('/history', getQuizHistory);

module.exports = router;
