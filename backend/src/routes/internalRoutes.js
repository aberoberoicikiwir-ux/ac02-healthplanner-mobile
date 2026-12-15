'use strict';

const express = require('express');
const { requireInternalKey } = require('../middlewares/internalAuth');
const aiController = require('../controllers/aiController');
const { resetPasswordByAdmin } = require('../controllers/authController');

const router = express.Router();

// Semua route di sini butuh X-Internal-Key, BUKAN JWT pengguna.
router.use(requireInternalKey);
router.post('/ai/generate-weekly-plan', aiController.generate);
router.post('/users/reset-password', resetPasswordByAdmin);

module.exports = router;
