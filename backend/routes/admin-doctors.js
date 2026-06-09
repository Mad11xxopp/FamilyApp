const express = require('express');
const db = require('../database/db');
const { authenticate, authorize } = require('../middleware/auth');
const doctorService = require('../services/doctor-service');

const router = express.Router();

router.use(authenticate, authorize('Admin'));

function send(handler) {
  return (req, res) => {
    try {
      handler(req, res);
    } catch (error) {
      res.status(error.statusCode || 500).json({ error: error.message });
    }
  };
}

function serializeDoctor(row) {
  return {
    id: row.user_id,
    email: row.email,
    fullName: row.full_name,
    phoneNumber: row.phone_number,
    clinicName: row.clinic_name,
    specialization: row.specialization,
    medicalLicenseNumber: row.medical_license_number,
    yearsOfExperience: row.years_of_experience,
    city: row.city,
    country: row.country,
    status: row.status,
    rejectionReason: row.rejection_reason,
    documents: (row.documents || []).map((doc) => ({
      id: doc.id,
      documentType: doc.document_type,
      fileUrl: doc.file_url,
      status: doc.status,
      uploadedAt: doc.uploaded_at,
    })),
  };
}

router.get('/pending', send((req, res) => {
  const rows = db.prepare(`
    SELECT p.user_id
    FROM doctor_profiles p
    WHERE p.status = 'pending_verification'
    ORDER BY datetime(p.created_at) ASC
  `).all();

  res.json({
    doctors: rows
      .map((row) => doctorService.doctorForAdmin(row.user_id))
      .filter(Boolean)
      .map(serializeDoctor),
  });
}));

router.patch('/:doctorId/approve', send((req, res) => {
  const doctor = doctorService.approveDoctor({
    doctorId: req.params.doctorId,
    admin: req.user,
  });
  res.json({ doctor: serializeDoctor(doctor) });
}));

router.patch('/:doctorId/reject', send((req, res) => {
  const doctor = doctorService.rejectDoctor({
    doctorId: req.params.doctorId,
    admin: req.user,
    reason: req.body.reason || 'Rejected by admin.',
  });
  res.json({ doctor: serializeDoctor(doctor) });
}));

module.exports = router;
