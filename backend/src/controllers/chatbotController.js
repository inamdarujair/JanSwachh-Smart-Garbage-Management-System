const axios = require('axios');

// @desc    Process chatbot message
// @route   POST /api/chatbot
// @access  Public (or Private depending on requirements, assuming public for Phase 8)
const chatWithMessage = async (req, res, next) => {
  try {
    const { message, language } = req.body;

    if (!message) {
      return res.status(400).json({ success: false, error: 'Message is required' });
    }

    const AI_SERVICE_URL = process.env.AI_SERVICE_URL || 'http://localhost:5001';

    const aiResponse = await axios.post(`${AI_SERVICE_URL}/ai/chatbot`, {
      message,
      language: language || 'en'
    });

    res.status(200).json({
      success: true,
      data: aiResponse.data
    });
  } catch (error) {
    console.error('AI Chatbot Error:', error.response?.data || error.message);
    res.status(500).json({ success: false, error: 'AI Chatbot service failed' });
  }
};

module.exports = { chatWithMessage };
