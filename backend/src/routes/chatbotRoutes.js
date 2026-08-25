const express = require('express');
const { chatWithMessage } = require('../controllers/chatbotController');

const router = express.Router();

router.post('/', chatWithMessage);

module.exports = router;
