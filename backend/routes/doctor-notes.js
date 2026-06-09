const express = require('express');
const db = require('../database/db');
const { authenticate } = require('../middleware/auth');
const doctorService = require('../services/doctor-service');
const auditService = require('../services/audit-service');
const notificationService = require('../services/notificationService');

const router = express.Router();

router.use(authenticate);

function send(handler) {
  return async (req, res) => {
    try {
      await handler(req, res);
    } catch (error) {
      res.status(error.statusCode || 500).json({ error: error.message });
    }
  };
}

function jsonArray(value) {
  if (Array.isArray(value)) return value;
  if (typeof value === 'string') {
    try {
      const parsed = JSON.parse(value);
      return Array.isArray(parsed) ? parsed : [];
    } catch {
      return [];
    }
  }
  return [];
}

function serializeNote(row) {
  return {
    id: row.id,
    doctorId: row.doctor_id,
    doctorName: row.doctor_name,
    childId: row.child_id,
    childName: row.child_name,
    familyId: row.family_id,
    appointmentId: row.appointment_id,
    title: row.title,
    symptoms: row.symptoms,
    diagnosis: row.diagnosis,
    treatmentPlan: row.treatment_plan,
    prescriptions: row.prescriptions,
    recommendations: row.recommendations,
    parentResponse: row.parent_response,
    followUpDate: row.follow_up_date,
    attachments: jsonArray(row.attachments),
    createdAt: row.created_at,
    updatedAt: row.updated_at,
  };
}

function noteById(noteId) {
  return db.prepare(`
    SELECT n.*, doctor.name AS doctor_name, child.name AS child_name
    FROM doctor_notes n
    JOIN users doctor ON doctor.id = n.doctor_id
    JOIN users child ON child.id = n.child_id
    WHERE n.id = ?
  `).get(noteId);
}

function ensureCanReadNote(user, note) {
  if (!note) {
    const error = new Error('Doctor note not found.');
    error.statusCode = 404;
    throw error;
  }

  if (user.role === 'Doctor') {
    doctorService.assertDoctorChildAccess({
      doctor: user,
      childId: note.child_id,
      category: 'doctor_notes',
    });
    return;
  }

  const child = doctorService.parentCanAccessChild({
    parent: user,
    childId: note.child_id,
  });
  if (!child || note.family_id !== user.family_id) {
    const error = new Error('Access denied.');
    error.statusCode = 403;
    throw error;
  }
}

router.get('/child/:childId', send((req, res) => {
  const childId = Number(req.params.childId);
  let familyId;

  if (req.user.role === 'Doctor') {
    const { child } = doctorService.assertDoctorChildAccess({
      doctor: req.user,
      childId,
      category: 'doctor_notes',
    });
    familyId = child.family_id;
  } else {
    const child = doctorService.parentCanAccessChild({
      parent: req.user,
      childId,
    });
    if (!child) {
      return res.status(403).json({ error: 'Access denied.' });
    }
    familyId = req.user.family_id;
  }

  const rows = db.prepare(`
    SELECT n.*, doctor.name AS doctor_name, child.name AS child_name
    FROM doctor_notes n
    JOIN users doctor ON doctor.id = n.doctor_id
    JOIN users child ON child.id = n.child_id
    WHERE n.family_id = ? AND n.child_id = ?
    ORDER BY datetime(n.created_at) DESC
  `).all(familyId, childId);

  auditService.logAction({
    familyId,
    actor: req.user,
    action: 'doctor_notes.viewed',
    entityType: 'child',
    entityId: childId,
    metadata: { role: req.user.role },
  });

  res.json({ notes: rows.map(serializeNote) });
}));

router.get('/:noteId/pdf', send((req, res) => {
  const note = noteById(Number(req.params.noteId));
  ensureCanReadNote(req.user, note);

  const pdfText = [
    '%PDF-1.1',
    '1 0 obj << /Type /Catalog /Pages 2 0 R >> endobj',
    '2 0 obj << /Type /Pages /Kids [3 0 R] /Count 1 >> endobj',
    '3 0 obj << /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] /Contents 4 0 R >> endobj',
    `4 0 obj << /Length 220 >> stream\nBT /F1 12 Tf 72 720 Td (Doctor note: ${String(note.title).replace(/[()]/g, '')}) Tj 0 -20 Td (Diagnosis: ${String(note.diagnosis || '').replace(/[()]/g, '')}) Tj 0 -20 Td (Treatment: ${String(note.treatment_plan || '').replace(/[()]/g, '')}) Tj ET\nendstream endobj`,
    'xref',
    '0 5',
    '0000000000 65535 f ',
    'trailer << /Root 1 0 R /Size 5 >>',
    'startxref',
    '0',
    '%%EOF',
  ].join('\n');

  auditService.logAction({
    familyId: note.family_id,
    actor: req.user,
    action: 'doctor_note.pdf_exported',
    entityType: 'doctor_note',
    entityId: note.id,
  });

  res.type('application/pdf').send(Buffer.from(pdfText, 'utf8'));
}));

router.post('/', send(async (req, res) => {
  const { childId, child_id, appointmentId, appointment_id, title } = req.body;
  if (req.user.role !== 'Doctor') {
    return res.status(403).json({ error: 'Only doctors can create doctor notes.' });
  }
  if (!title) {
    return res.status(400).json({ error: 'title is required.' });
  }

  const { child } = doctorService.assertDoctorChildAccess({
    doctor: req.user,
    childId: Number(childId || child_id),
    category: 'doctor_notes',
  });

  const result = db.prepare(`
    INSERT INTO doctor_notes (
      doctor_id, child_id, family_id, appointment_id, title, symptoms,
      diagnosis, treatment_plan, prescriptions, recommendations,
      follow_up_date, attachments, encrypted_payload
    )
    VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
  `).run(
    req.user.id,
    child.id,
    child.family_id,
    appointmentId || appointment_id || null,
    title,
    req.body.symptoms || null,
    req.body.diagnosis || null,
    req.body.treatmentPlan || req.body.treatment_plan || null,
    req.body.prescriptions || null,
    req.body.recommendations || null,
    req.body.followUpDate || req.body.follow_up_date || null,
    JSON.stringify(jsonArray(req.body.attachments)),
    req.body.encryptedPayload || req.body.encrypted_payload || null
  );

  const created = noteById(result.lastInsertRowid);
  auditService.logAction({
    familyId: child.family_id,
    actor: req.user,
    action: 'doctor_note.created',
    entityType: 'doctor_note',
    entityId: created.id,
    metadata: { childId: child.id },
  });

  await notificationService.createAndSendNotification({
    familyId: child.family_id,
    recipientUserIds: doctorService.parentIdsForFamily(child.family_id),
    createdBy: req.user.id,
    title: 'New doctor note',
    body: `${req.user.name} added a medical note for ${child.name}.`,
    category: 'medical',
    sourceModule: 'doctor_notes',
    sourceId: created.id,
    payload: { childId: String(child.id), noteId: String(created.id) },
  });

  res.status(201).json(serializeNote(created));
}));

router.patch('/:noteId', send((req, res) => {
  const existing = noteById(Number(req.params.noteId));
  ensureCanReadNote(req.user, existing);

  const isParent = ['Admin', 'Parent'].includes(req.user.role);
  if (isParent) {
    db.prepare(`
      UPDATE doctor_notes
      SET parent_response = ?, updated_at = datetime('now')
      WHERE id = ?
    `).run(
      req.body.parentResponse || req.body.parent_response || null,
      existing.id
    );

    const updated = noteById(existing.id);
    auditService.logAction({
      familyId: updated.family_id,
      actor: req.user,
      action: 'doctor_note.parent_responded',
      entityType: 'doctor_note',
      entityId: updated.id,
    });
    return res.json(serializeNote(updated));
  }

  if (req.user.role !== 'Doctor' || existing.doctor_id !== req.user.id) {
    return res.status(403).json({ error: 'Doctors can edit only their own notes.' });
  }

  db.prepare(`
    UPDATE doctor_notes
    SET title = ?,
        symptoms = ?,
        diagnosis = ?,
        treatment_plan = ?,
        prescriptions = ?,
        recommendations = ?,
        follow_up_date = ?,
        attachments = ?,
        updated_at = datetime('now')
    WHERE id = ?
  `).run(
    req.body.title ?? existing.title,
    req.body.symptoms ?? existing.symptoms,
    req.body.diagnosis ?? existing.diagnosis,
    req.body.treatmentPlan ?? req.body.treatment_plan ?? existing.treatment_plan,
    req.body.prescriptions ?? existing.prescriptions,
    req.body.recommendations ?? existing.recommendations,
    req.body.followUpDate ?? req.body.follow_up_date ?? existing.follow_up_date,
    req.body.attachments === undefined ? existing.attachments : JSON.stringify(jsonArray(req.body.attachments)),
    existing.id
  );

  const updated = noteById(existing.id);
  auditService.logAction({
    familyId: updated.family_id,
    actor: req.user,
    action: 'doctor_note.updated',
    entityType: 'doctor_note',
    entityId: updated.id,
  });

  res.json(serializeNote(updated));
}));

router.delete('/:noteId', send((req, res) => {
  const existing = noteById(Number(req.params.noteId));
  ensureCanReadNote(req.user, existing);

  const isParent = ['Admin', 'Parent'].includes(req.user.role);
  const isOwnDoctor = req.user.role === 'Doctor' && existing.doctor_id === req.user.id;
  if (!isParent && !isOwnDoctor) {
    return res.status(403).json({ error: 'Access denied.' });
  }

  db.prepare('DELETE FROM doctor_notes WHERE id = ?').run(existing.id);
  auditService.logAction({
    familyId: existing.family_id,
    actor: req.user,
    action: 'doctor_note.deleted',
    entityType: 'doctor_note',
    entityId: existing.id,
  });

  res.json({ message: 'Doctor note deleted.' });
}));

module.exports = router;
