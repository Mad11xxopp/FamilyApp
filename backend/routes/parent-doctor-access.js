const express = require('express');
const { authenticate, authorize, requireFamilyScope } = require('../middleware/auth');
const doctorService = require('../services/doctor-service');

const router = express.Router();

router.use(authenticate, requireFamilyScope, authorize('Admin', 'Parent'));

function send(handler) {
  return (req, res) => {
    try {
      handler(req, res);
    } catch (error) {
      res.status(error.statusCode || 500).json({ error: error.message });
    }
  };
}

function serializeAccess(row) {
  return {
    id: row.id,
    doctorId: row.doctor_id,
    childId: row.child_id,
    familyId: row.family_id,
    approvedByParentId: row.approved_by_parent_id,
    accessStatus: row.access_status,
    allowedCategories: doctorService.parseJsonArray(row.allowed_categories),
    expiresAt: row.expires_at,
    createdAt: row.created_at,
    updatedAt: row.updated_at,
    childName: row.child_name,
    doctorName: row.doctor_name,
    familyName: row.family_name,
    specialization: row.specialization,
    clinicName: row.clinic_name,
    medicalLicenseNumber: row.medical_license_number,
  };
}

function serializeDoctor(row) {
  return {
    id: row.id,
    email: row.email,
    fullName: row.full_name || row.name,
    clinicName: row.clinic_name,
    specialization: row.specialization,
    medicalLicenseNumber: row.medical_license_number,
    city: row.city,
    country: row.country,
    status: row.status || row.doctor_status,
  };
}

router.get('/', send((req, res) => {
  res.json({
    requests: doctorService.accessRowsForFamily(req.user.family_id)
      .map(serializeAccess),
  });
}));

router.get('/doctors', send((req, res) => {
  res.json({
    doctors: doctorService.listDoctorAccounts().map(serializeDoctor),
  });
}));

router.get('/pending', send((req, res) => {
  res.json({
    requests: doctorService.pendingAccessForFamily(req.user.family_id)
      .map(serializeAccess),
  });
}));

router.post('/grant', send((req, res) => {
  const access = doctorService.grantChildAccess({
    parent: req.user,
    body: req.body,
  });
  res.status(201).json({ access: serializeAccess(access) });
}));

router.post('/approve', send((req, res) => {
  const access = doctorService.approveChildAccess({
    parent: req.user,
    body: req.body,
  });
  res.json({ access: serializeAccess(access) });
}));

router.post('/reject', send((req, res) => {
  const access = doctorService.rejectChildAccess({
    parent: req.user,
    body: req.body,
  });
  res.json({ access: serializeAccess(access) });
}));

router.delete('/:accessId', send((req, res) => {
  doctorService.revokeChildAccess({
    parent: req.user,
    accessId: Number(req.params.accessId),
  });
  res.json({ message: 'Doctor access revoked.' });
}));

module.exports = router;
