// routes/notificationRoutes.js
// Global notification center + Firebase Cloud Messaging endpoints.

const express = require('express');
const { authenticate, requireFamilyScope } = require('../middleware/auth');
const notificationController = require('../controllers/notificationController');

const router = express.Router();

router.use(authenticate, requireFamilyScope);

router.post('/register-token', notificationController.registerToken);
router.post('/send', notificationController.send);
router.get('/', notificationController.list);
router.patch('/:id/read', notificationController.markRead);
router.delete('/:id', notificationController.remove);

module.exports = router;
