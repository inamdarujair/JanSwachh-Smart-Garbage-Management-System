const { postToAi, formatAiError } = require('../config/aiClient');

// @desc    Process chatbot message with conversation context
// @route   POST /api/chatbot
// @access  Public / Authenticated
const chatWithMessage = async (req, res) => {
  try {
    const { message, language, session_id, history } = req.body;

    if (typeof message !== 'string' || !message.trim()) {
      return res.status(400).json({ success: false, error: 'Please enter a valid message.' });
    }

    if (message.trim().length > 1000) {
      return res.status(400).json({ success: false, error: 'Message cannot exceed 1000 characters.' });
    }

    const sanitizedHistory = Array.isArray(history)
      ? history
          .filter((item) => item && typeof item.content === 'string' && item.content.trim())
          .slice(-8)
          .map((item) => ({
            role: item.role === 'user' ? 'user' : 'assistant',
            content: item.content.trim().slice(0, 500),
          }))
      : [];

    const aiData = await postToAi(
      '/ai/chatbot',
      {
        message: message.trim(),
        language: language || 'en',
        session_id: session_id || null,
        history: sanitizedHistory,
      },
      30000
    );

    res.status(200).json({
      success: true,
      data: aiData,
    });
  } catch (error) {
    const { status, message } = formatAiError(error, 'AI Chatbot service failed');
    console.error('AI Chatbot Error:', message);
    res.status(status).json({ success: false, error: message });
  }
};

module.exports = { chatWithMessage };
