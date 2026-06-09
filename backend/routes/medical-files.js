const express = require('express');
const db = require('../database/db');
const { authenticate } = require('../middleware/auth');
const doctorService = require('../services/doctor-service');
const auditService = require('../services/audit-service');

const router = express.Router();

router.use(authenticate);

function send(handler) {
  return (req, res) => {
    try {
      handler(req, res);
    } catch (error) {
      res.status(error.statusCode || 500).json({ error: error.message });
    }
  };
}

function serializeFile(row) {
  return {
    id: row.id,
    familyId: row.family_id,
    childId: row.child_id,
    uploadedBy: row.uploaded_by,
    uploadedByName: row.uploaded_by_name,
    fileName: row.file_name,
    fileUrl: row.file_url,
    fileType: row.file_type,
    appointmentId: row.appointment_id,
    createdAt: row.created_at,
  };
}

function canUseChildMedicalFiles(user, childId) {
  if (user.role === 'Doctor') {
    return doctorService.assertDoctorChildAccess({
      doctor: user,
      childId,
      category: 'documents',
    }).child;
  }
  const child = doctorService.parentCanAccessChild({ parent: user, childId });
  if (!child) {
    const error = new Error('Access denied.');
    error.statusCode = 403;
    throw error;
  }
  return child;
}

router.post('/upload', send((req, res) => {
  const childId = Number(req.body.childId || req.body.child_id);
  const child = canUseChildMedicalFiles(req.user, childId);
  const fileName = String(req.body.fileName || req.body.file_name || '').trim();
  const fileUrl = String(req.body.fileUrl || req.body.file_url || req.body.storagePath || '').trim();
  const fileType = String(req.body.fileType || req.body.file_type || 'document').trim();

  if (!fileName || !fileUrl) {
    return res.status(400).json({ error: 'fileName and fileUrl are required.' });
  }

  const result = db.prepare(`
    INSERT INTO medical_files (
      family_id, child_id, uploaded_by, file_name, file_url, file_type, appointment_id
    )
    VALUES (?, ?, ?, ?, ?, ?, ?)
  `).run(
    child.family_id,
    child.id,
    req.user.id,
    fileName,
    fileUrl,
    fileType,
    req.body.appointmentId || req.body.appointment_id || null
  );

  const created = db.prepare(`
    SELECT f.*, u.name AS uploaded_by_name
    FROM medical_files f
    JOIN users u ON u.id = f.uploaded_by
    WHERE f.id = ?
  `).get(result.lastInsertRowid);

  auditService.logAction({
    familyId: child.family_id,
    actor: req.user,
    action: 'medical_file.uploaded',
    entityType: 'medical_file',
    entityId: created.id,
    metadata: { childId: child.id, fileType },
  });

  res.status(201).json(serializeFile(created));
}));

router.get('/child/:childId', send((req, res) => {
  const childId = Number(req.params.childId);
  const child = canUseChildMedicalFiles(req.user, childId);
  const rows = db.prepare(`
    SELECT f.*, u.name AS uploaded_by_name
    FROM medical_files f
    JOIN users u ON u.id = f.uploaded_by
    WHERE f.family_id = ? AND f.child_id = ?
    ORDER BY datetime(f.created_at) DESC
  `).all(child.family_id, child.id);

  auditService.logAction({
    familyId: child.family_id,
    actor: req.user,
    action: 'medical_files.viewed',
    entityType: 'child',
    entityId: child.id,
  });

  res.json({ files: rows.map(serializeFile) });
}));

module.exports = router;
