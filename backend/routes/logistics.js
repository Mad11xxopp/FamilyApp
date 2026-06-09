// routes/logistics.js
// Pickup/drop-off route planning, scoped to the authenticated family.

const express = require('express');
const { authenticate, authorize, requireFamilyScope } = require('../middleware/auth');
const auditService = require('../services/audit-service');
const routePlanner = require('../services/route-planner-service');

const router = express.Router();

router.use(authenticate, requireFamilyScope);

router.post('/route-plan', authorize('Admin', 'Parent', 'Caregiver'), async (req, res) => {
  try {
    const plan = await routePlanner.createRoutePlan({
      ...req.body,
      familyId: req.user.family_id,
    });

    auditService.logAction({
      familyId: req.user.family_id,
      actor: req.user,
      action: 'logistics.route_planned',
      entityType: 'logistics_route_plan',
      entityId: null,
      metadata: {
        canMakeIt: plan.canMakeIt,
        selectedParent: plan.selectedParent?.name,
        stopCount: plan.routeOrder.length,
        matrixSource: plan.matrixSource,
      },
    });

    res.json(plan);
  } catch (error) {
    const statusCode = error.statusCode || 500;
    res.status(statusCode).json({ error: error.message });
  }
});

module.exports = router;
