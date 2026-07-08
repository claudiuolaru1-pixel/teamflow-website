const { onCall, onRequest, HttpsError } = require('firebase-functions/v2/https');
const { defineSecret } = require('firebase-functions/params');
const { initializeApp } = require('firebase-admin/app');
const { getFirestore, FieldValue } = require('firebase-admin/firestore');
const { getAuth } = require('firebase-admin/auth');
const { getMessaging } = require('firebase-admin/messaging');

initializeApp();
const db  = getFirestore();
const auth = getAuth();
const fcm  = getMessaging();

const REGION = 'europe-west1';
const TRIAL_DAYS = 14;

// ── Secrets (set via: firebase functions:secrets:set STRIPE_SECRET_KEY) ──
const stripeSecretKey     = defineSecret('STRIPE_SECRET_KEY');
const stripeWebhookSecret = defineSecret('STRIPE_WEBHOOK_SECRET');

// ── Stripe price IDs ──────────────────────────────────────────────────────
const PRICE_IDS = {
  starter:    'price_1TeG3r2I4yrtuvQZHH7hH1xM',
  basic:      'price_1TeG3x2I4yrtuvQZLLodQlzD',
  standard:   'price_1TeG422I4yrtuvQZK5Rtf5LV',
  pro:        'price_1TeG472I4yrtuvQZqgFjro9p',
  business:   'price_1TeG4C2I4yrtuvQZqinxlqRF',
  enterprise: 'price_1TeG4H2I4yrtuvQZaGV8xtD6',
};

const PLAN_LIMITS = {
  starter: 20, basic: 50, standard: 100,
  pro: 150, business: 300, enterprise: 999999,
};

function planForCount(count) {
  if (count <= 20)  return 'starter';
  if (count <= 50)  return 'basic';
  if (count <= 100) return 'standard';
  if (count <= 150) return 'pro';
  if (count <= 300) return 'business';
  return 'enterprise';
}

function genCode(prefix, len = 4) {
  const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  let code = prefix + '-';
  for (let i = 0; i < len; i++) code += chars[Math.floor(Math.random() * chars.length)];
  return code;
}

async function uniqueCode(field, prefix) {
  let code; let taken = true;
  while (taken) {
    code = genCode(prefix);
    const snap = await db.collection('organizations').where(field, '==', code).limit(1).get();
    taken = !snap.empty;
  }
  return code;
}

// ── createSetupIntent ─────────────────────────────────────────────────────
// Called after Firebase Auth user is created. Creates Stripe customer +
// SetupIntent so the app can collect and verify card details (€0 auth).
exports.createSetupIntent = onCall(
  { region: REGION, secrets: [stripeSecretKey] },
  async (req) => {
    if (!req.auth) throw new HttpsError('unauthenticated', 'Not signed in.');
    const stripe = require('stripe')(stripeSecretKey.value());

    const { email, name, employeeCount } = req.data;
    const plan = planForCount(parseInt(employeeCount) || 1);

    // Create Stripe customer
    const customer = await stripe.customers.create({
      email, name,
      metadata: { firebaseUid: req.auth.uid, plan },
    });

    // Create SetupIntent (€0 card verification)
    const setupIntent = await stripe.setupIntents.create({
      customer: customer.id,
      payment_method_types: ['card'],
      usage: 'off_session',
      metadata: { firebaseUid: req.auth.uid, plan, employeeCount: String(employeeCount) },
    });

    // Store customer ID temporarily so finalizeRegistration can use it
    await db.collection('stripe_pending').doc(req.auth.uid).set({
      stripeCustomerId: customer.id,
      plan,
      employeeCount: parseInt(employeeCount) || 1,
      createdAt: FieldValue.serverTimestamp(),
    });

    return {
      clientSecret: setupIntent.client_secret,
      plan,
      priceId: PRICE_IDS[plan],
      trialEnds: new Date(Date.now() + TRIAL_DAYS * 24 * 60 * 60 * 1000).toISOString(),
    };
  }
);

// ── finalizeRegistration ──────────────────────────────────────────────────
// Called after card is confirmed. Creates the org, subscription with trial,
// and sets custom claims.
exports.finalizeRegistration = onCall(
  { region: REGION, secrets: [stripeSecretKey] },
  async (req) => {
    if (!req.auth) throw new HttpsError('unauthenticated', 'Not signed in.');
    const stripe = require('stripe')(stripeSecretKey.value());

    const { orgType, orgName, ownerName, employerCode } = req.data;
    if (!orgType || !orgName?.trim() || !ownerName?.trim())
      throw new HttpsError('invalid-argument', 'Missing required fields.');

    const uid = req.auth.uid;

    // Retrieve pending Stripe data
    const pendingDoc = await db.collection('stripe_pending').doc(uid).get();
    if (!pendingDoc.exists)
      throw new HttpsError('not-found', 'Setup not found. Please start again.');

    const { stripeCustomerId, plan, employeeCount } = pendingDoc.data();

    // Create subscription with 14-day trial
    const subscription = await stripe.subscriptions.create({
      customer: stripeCustomerId,
      items: [{ price: PRICE_IDS[plan] }],
      trial_period_days: TRIAL_DAYS,
      payment_settings: { save_default_payment_method: 'on_subscription' },
      expand: ['latest_invoice.payment_intent'],
    });

    // Generate unique org codes
    const companyCode  = await uniqueCode('companyCode', 'TF');
    const employeeCode = await uniqueCode('employeeCode', 'EMP');

    const trialEnd = new Date(subscription.trial_end * 1000);

    const orgRef  = db.collection('organizations').doc();
    const userRef = db.collection('users').doc(uid);
    const batch   = db.batch();

    batch.set(orgRef, {
      type: orgType, name: orgName.trim(), adminUserId: uid,
      plan, employeeCount,
      companyCode, employeeCode,
      stripeCustomerId,
      stripeSubscriptionId: subscription.id,
      subscriptionStatus: 'trial',
      trialEndsAt: trialEnd,
      currency: 'EUR', timezone: 'Europe/Brussels',
      createdAt: FieldValue.serverTimestamp(),
    });

    batch.set(userRef, {
      orgId: orgRef.id, orgType, role: 'admin',
      name: ownerName.trim(), email: req.auth.token.email || '',
      active: true, locationIds: [], fcmToken: null,
      createdAt: FieldValue.serverTimestamp(),
    });

    await batch.commit();

    // Clean up pending record
    await db.collection('stripe_pending').doc(uid).delete();

    // Link to employer if code provided
    if (employerCode?.trim() && orgType !== 'employer') {
      const empSnap = await db.collection('organizations')
        .where('companyCode', '==', employerCode.trim().toUpperCase())
        .where('type', '==', 'employer').limit(1).get();
      if (!empSnap.empty) {
        await db.collection('org_links').add({
          employerId: empSnap.docs[0].id, linkedOrgId: orgRef.id,
          linkedOrgType: orgType, status: 'active',
          createdAt: FieldValue.serverTimestamp(),
        });
      }
    }

    await auth.setCustomUserClaims(uid, {
      orgId: orgRef.id, orgType, role: 'admin', name: ownerName.trim(),
    });

    return {
      orgId: orgRef.id, companyCode, employeeCode,
      plan, trialEndsAt: trialEnd.toISOString(),
    };
  }
);

// ── stripeWebhook ─────────────────────────────────────────────────────────
// HTTP function — register this URL in your Stripe dashboard:
// https://europe-west1-teamflow-app-54283.cloudfunctions.net/stripeWebhook
exports.stripeWebhook = onRequest(
  { region: REGION, secrets: [stripeSecretKey, stripeWebhookSecret] },
  async (req, res) => {
    const stripe = require('stripe')(stripeSecretKey.value());
    const sig    = req.headers['stripe-signature'];
    let event;

    try {
      event = stripe.webhooks.constructEvent(
        req.rawBody, sig, stripeWebhookSecret.value());
    } catch (err) {
      console.error('Webhook signature failed:', err.message);
      return res.status(400).send(`Webhook Error: ${err.message}`);
    }

    const obj = event.data.object;

    switch (event.type) {

      case 'customer.subscription.updated':
      case 'customer.subscription.created': {
        const status = obj.trial_end && obj.status === 'trialing' ? 'trial'
          : obj.status === 'active' ? 'active'
          : obj.status;
        const snap = await db.collection('organizations')
          .where('stripeSubscriptionId', '==', obj.id).limit(1).get();
        if (!snap.empty) {
          await snap.docs[0].ref.update({
            subscriptionStatus: status,
            trialEndsAt: obj.trial_end ? new Date(obj.trial_end * 1000) : null,
          });
        }
        break;
      }

      case 'customer.subscription.deleted': {
        const snap = await db.collection('organizations')
          .where('stripeSubscriptionId', '==', obj.id).limit(1).get();
        if (!snap.empty) {
          await snap.docs[0].ref.update({ subscriptionStatus: 'cancelled' });
        }
        break;
      }

      case 'invoice.payment_succeeded': {
        if (obj.billing_reason === 'subscription_cycle' || obj.billing_reason === 'subscription_create') {
          const customer = await stripe.customers.retrieve(obj.customer);
          const orgSnap = await db.collection('organizations')
            .where('stripeCustomerId', '==', obj.customer).limit(1).get();
          if (!orgSnap.empty) {
            const org = orgSnap.docs[0].data();
            // Log payment for invoice tracking
            await db.collection('payments').add({
              orgId: orgSnap.docs[0].id,
              orgName: org.name,
              adminEmail: customer.email,
              amount: obj.amount_paid / 100,
              currency: obj.currency.toUpperCase(),
              plan: org.plan,
              invoiceId: obj.id,
              invoiceUrl: obj.hosted_invoice_url,
              invoicePdf: obj.invoice_pdf,
              status: 'paid',
              invoiceSent: false,
              paidAt: new Date(obj.status_transitions.paid_at * 1000),
              createdAt: FieldValue.serverTimestamp(),
            });
            // Update org to active
            await orgSnap.docs[0].ref.update({ subscriptionStatus: 'active' });
          }
        }
        break;
      }

      case 'invoice.payment_failed': {
        const orgSnap = await db.collection('organizations')
          .where('stripeCustomerId', '==', obj.customer).limit(1).get();
        if (!orgSnap.empty) {
          await orgSnap.docs[0].ref.update({ subscriptionStatus: 'past_due' });
        }
        break;
      }
    }

    res.json({ received: true });
  }
);

// ── getPaymentHistory ─────────────────────────────────────────────────────
// Only accessible to the super-admin (your own Firebase UID).
// Set SUPER_ADMIN_UID in Firebase config.
exports.getPaymentHistory = onCall({ region: REGION }, async (req) => {
  if (!req.auth) throw new HttpsError('unauthenticated', 'Not signed in.');
  // Allow org admins to see their own payments, and the super admin to see all
  const { orgId, role } = req.auth.token;
  let query = db.collection('payments').orderBy('paidAt', 'desc').limit(100);
  if (role !== 'super_admin') {
    query = db.collection('payments').where('orgId', '==', orgId)
      .orderBy('paidAt', 'desc').limit(24);
  }
  const snap = await query.get();
  return {
    payments: snap.docs.map(d => ({
      paymentId: d.id, ...d.data(),
      paidAt: d.data().paidAt?.toDate?.()?.toISOString(),
      createdAt: d.data().createdAt?.toDate?.()?.toISOString(),
    })),
  };
});

// ── markInvoiceSent ───────────────────────────────────────────────────────
exports.markInvoiceSent = onCall({ region: REGION }, async (req) => {
  if (!req.auth) throw new HttpsError('unauthenticated', 'Not signed in.');
  const { paymentId } = req.data;
  await db.collection('payments').doc(paymentId).update({ invoiceSent: true });
  return { success: true };
});

// ── cancelSubscription ────────────────────────────────────────────────────
exports.cancelSubscription = onCall(
  { region: REGION, secrets: [stripeSecretKey] },
  async (req) => {
    if (!req.auth) throw new HttpsError('unauthenticated', 'Not signed in.');
    const { orgId, role } = req.auth.token;
    if (role !== 'admin') throw new HttpsError('permission-denied', 'Admins only.');
    const stripe = require('stripe')(stripeSecretKey.value());
    const orgDoc = await db.collection('organizations').doc(orgId).get();
    const { stripeSubscriptionId } = orgDoc.data();
    await stripe.subscriptions.cancel(stripeSubscriptionId);
    await orgDoc.ref.update({ subscriptionStatus: 'cancelled' });
    return { success: true };
  }
);

// ── validateEmployeeCode ──────────────────────────────────────────────────
exports.validateEmployeeCode = onCall({ region: REGION }, async (req) => {
  const { code } = req.data;
  if (!code) throw new HttpsError('invalid-argument', 'Missing code.');

  // Check if it's a personal invitation code
  if (code.startsWith('INV-')) {
    const invSnap = await db.collection('invitations')
      .where('code', '==', code.trim().toUpperCase())
      .where('status', '==', 'pending').limit(1).get();
    if (invSnap.empty) throw new HttpsError('not-found', 'Invitation not found or already used.');
    const inv = invSnap.docs[0].data();
    const orgDoc = await db.collection('organizations').doc(inv.orgId).get();
    return {
      orgId: inv.orgId, orgName: orgDoc.data().name,
      orgType: orgDoc.data().type,
      prefillEmail: inv.email || null,
      prefillPhone: inv.phone || null,
      prefillName: inv.name || null,
      invitationId: invSnap.docs[0].id,
    };
  }

  // Org-wide EMP code
  const snap = await db.collection('organizations')
    .where('employeeCode', '==', code.trim().toUpperCase()).limit(1).get();
  if (snap.empty) throw new HttpsError('not-found', 'Code not found.');
  const org = snap.docs[0];

  // Check subscription is active (trial or paid)
  const status = org.data().subscriptionStatus;
  if (!['trial', 'active'].includes(status))
    throw new HttpsError('failed-precondition', 'Company subscription is not active.');

  return { orgId: org.id, orgName: org.data().name, orgType: org.data().type };
});

// ── completeEmployeeRegistration ──────────────────────────────────────────
exports.completeEmployeeRegistration = onCall({ region: REGION }, async (req) => {
  if (!req.auth) throw new HttpsError('unauthenticated', 'Not signed in.');
  const { name, orgId, invitationId } = req.data;
  if (!name?.trim() || !orgId) throw new HttpsError('invalid-argument', 'Missing fields.');

  const uid    = req.auth.uid;
  const orgDoc = await db.collection('organizations').doc(orgId).get();
  if (!orgDoc.exists) throw new HttpsError('not-found', 'Organisation not found.');

  const plan  = orgDoc.data().plan ?? 'starter';
  const limit = PLAN_LIMITS[plan] ?? 20;
  const count = (await db.collection('users')
    .where('orgId', '==', orgId).where('active', '==', true).count().get()).data().count;
  if (count >= limit)
    throw new HttpsError('resource-exhausted', `Employee limit reached for the ${plan} plan.`);

  const orgType = orgDoc.data().type;
  await db.collection('users').doc(uid).set({
    orgId, orgType, role: 'employee',
    name: name.trim(), email: req.auth.token.email || '',
    active: true, locationIds: [], fcmToken: null,
    createdAt: FieldValue.serverTimestamp(),
  });

  // Mark invitation as used
  if (invitationId) {
    await db.collection('invitations').doc(invitationId).update({
      status: 'accepted', acceptedAt: FieldValue.serverTimestamp(), acceptedByUid: uid,
    });
  }

  await auth.setCustomUserClaims(uid, {
    orgId, orgType, role: 'employee', name: name.trim(),
  });

  return { orgName: orgDoc.data().name };
});

// ── inviteEmployee ────────────────────────────────────────────────────────
exports.inviteEmployee = onCall({ region: REGION }, async (req) => {
  if (!req.auth) throw new HttpsError('unauthenticated', 'Not signed in.');
  const { role, orgId } = req.auth.token;
  if (!['admin', 'hr_planning'].includes(role))
    throw new HttpsError('permission-denied', 'Insufficient permissions.');

  const { name, email, phone } = req.data;
  if (!name?.trim() || (!email && !phone))
    throw new HttpsError('invalid-argument', 'Name and email or phone required.');

  // Check employee limit
  const orgDoc = await db.collection('organizations').doc(orgId).get();
  const plan   = orgDoc.data().plan ?? 'starter';
  const limit  = PLAN_LIMITS[plan] ?? 20;
  const count  = (await db.collection('users')
    .where('orgId', '==', orgId).where('active', '==', true).count().get()).data().count;
  if (count >= limit)
    throw new HttpsError('resource-exhausted', `Employee limit reached for the ${plan} plan.`);

  // Generate unique invitation code
  let code; let taken = true;
  while (taken) {
    code = genCode('INV', 6);
    const snap = await db.collection('invitations')
      .where('code', '==', code).where('status', '==', 'pending').limit(1).get();
    taken = !snap.empty;
  }

  const ref = db.collection('invitations').doc();
  await ref.set({
    orgId, orgName: orgDoc.data().name,
    code, name: name.trim(),
    email: email?.trim() || null,
    phone: phone?.trim() || null,
    status: 'pending',
    invitedBy: req.auth.uid,
    createdAt: FieldValue.serverTimestamp(),
    expiresAt: new Date(Date.now() + 7 * 24 * 60 * 60 * 1000), // 7 days
  });

  return { invitationId: ref.id, code };
});

// ── getInvitations ────────────────────────────────────────────────────────
exports.getInvitations = onCall({ region: REGION }, async (req) => {
  if (!req.auth) throw new HttpsError('unauthenticated', 'Not signed in.');
  const { role, orgId } = req.auth.token;
  if (!['admin', 'hr_planning'].includes(role))
    throw new HttpsError('permission-denied', 'Insufficient permissions.');
  const snap = await db.collection('invitations')
    .where('orgId', '==', orgId).orderBy('createdAt', 'desc').limit(50).get();
  return {
    invitations: snap.docs.map(d => ({
      invitationId: d.id, ...d.data(),
      createdAt: d.data().createdAt?.toDate?.()?.toISOString(),
    })),
  };
});

// ── deleteEmployee ────────────────────────────────────────────────────────
exports.deleteEmployee = onCall({ region: REGION }, async (req) => {
  if (!req.auth) throw new HttpsError('unauthenticated', 'Not signed in.');
  const { role, orgId } = req.auth.token;
  if (!['admin', 'hr_planning'].includes(role))
    throw new HttpsError('permission-denied', 'Insufficient permissions.');

  const { userId } = req.data;
  if (!userId) throw new HttpsError('invalid-argument', 'Missing user ID.');

  // Verify the user belongs to the same org
  const userDoc = await db.collection('users').doc(userId).get();
  if (!userDoc.exists || userDoc.data().orgId !== orgId)
    throw new HttpsError('permission-denied', 'Cannot delete user from another org.');

  // Soft delete (deactivate) — preserves hours history
  await db.collection('users').doc(userId).update({
    active: false, deletedAt: FieldValue.serverTimestamp(), deletedBy: req.auth.uid,
  });

  // Disable Firebase Auth account
  try { await auth.updateUser(userId, { disabled: true }); } catch (_) {}

  return { success: true };
});

// ── logHours ──────────────────────────────────────────────────────────────
exports.logHours = onCall({ region: REGION }, async (req) => {
  if (!req.auth) throw new HttpsError('unauthenticated', 'Not signed in.');
  const { orgId } = req.auth.token;
  const { date, checkInTime, checkOutTime, breakMinutes, placeOfWork, notes, type } = req.data;
  if (!date) throw new HttpsError('invalid-argument', 'Missing date.');

  // Calculate hours from check-in/out minus break
  let hoursWorked = 0;
  let overtimeHours = 0;
  if (checkInTime && checkOutTime && type !== 'absent' && type !== 'sick') {
    const [inH, inM]   = checkInTime.split(':').map(Number);
    const [outH, outM] = checkOutTime.split(':').map(Number);
    const totalMins = (outH * 60 + outM) - (inH * 60 + inM) - (parseInt(breakMinutes) || 0);
    hoursWorked  = Math.max(0, totalMins / 60);
    overtimeHours = Math.max(0, hoursWorked - 8);
  }

  const existing = await db.collection('hours')
    .where('userId', '==', req.auth.uid).where('date', '==', date).limit(1).get();
  if (!existing.empty) throw new HttpsError('already-exists', 'Hours already logged for this date.');

  const ref = db.collection('hours').doc();
  await ref.set({
    userId: req.auth.uid, orgId, date,
    checkInTime: checkInTime || null,
    checkOutTime: checkOutTime || null,
    breakMinutes: parseInt(breakMinutes) || 0,
    hoursWorked, overtimeHours,
    placeOfWork: placeOfWork || '',
    notes: notes || '',
    type: type || 'work',
    status: 'pending',
    createdAt: FieldValue.serverTimestamp(),
  });

  return { entryId: ref.id, hoursWorked, overtimeHours };
});

// ── updateHours ───────────────────────────────────────────────────────────
exports.updateHours = onCall({ region: REGION }, async (req) => {
  if (!req.auth) throw new HttpsError('unauthenticated', 'Not signed in.');
  const { entryId, checkInTime, checkOutTime, breakMinutes, placeOfWork, notes, type } = req.data;
  if (!entryId) throw new HttpsError('invalid-argument', 'Missing entry ID.');

  const ref = db.collection('hours').doc(entryId);
  const doc = await ref.get();
  if (!doc.exists || doc.data().userId !== req.auth.uid)
    throw new HttpsError('permission-denied', 'Not your entry.');
  if (doc.data().status === 'approved')
    throw new HttpsError('failed-precondition', 'Approved entries cannot be edited.');

  let hoursWorked = 0; let overtimeHours = 0;
  const t = type || doc.data().type;
  if (checkInTime && checkOutTime && t !== 'absent' && t !== 'sick') {
    const [inH, inM]   = checkInTime.split(':').map(Number);
    const [outH, outM] = checkOutTime.split(':').map(Number);
    const totalMins = (outH * 60 + outM) - (inH * 60 + inM) - (parseInt(breakMinutes) || 0);
    hoursWorked   = Math.max(0, totalMins / 60);
    overtimeHours = Math.max(0, hoursWorked - 8);
  }

  await ref.update({
    checkInTime: checkInTime ?? doc.data().checkInTime,
    checkOutTime: checkOutTime ?? doc.data().checkOutTime,
    breakMinutes: parseInt(breakMinutes) ?? doc.data().breakMinutes,
    placeOfWork: placeOfWork ?? doc.data().placeOfWork,
    notes: notes ?? doc.data().notes,
    type: t, hoursWorked, overtimeHours,
    updatedAt: FieldValue.serverTimestamp(),
  });
  return { success: true };
});

// ── getUserHours ──────────────────────────────────────────────────────────
exports.getUserHours = onCall({ region: REGION }, async (req) => {
  if (!req.auth) throw new HttpsError('unauthenticated', 'Not signed in.');
  const { month, year, userId } = req.data;
  const targetId = userId || req.auth.uid;
  if (targetId !== req.auth.uid) {
    if (!['admin', 'hr_planning'].includes(req.auth.token.role))
      throw new HttpsError('permission-denied', 'Insufficient permissions.');
  }
  const startDate = `${year}-${String(month).padStart(2, '0')}-01`;
  const endDate   = `${year}-${String(month).padStart(2, '0')}-31`;
  const snap = await db.collection('hours')
    .where('userId', '==', targetId)
    .where('date', '>=', startDate).where('date', '<=', endDate)
    .orderBy('date').get();
  return {
    entries: snap.docs.map(d => ({ entryId: d.id, ...d.data(),
      createdAt: d.data().createdAt?.toDate?.()?.toISOString() })),
  };
});

// ── approveTimesheet ──────────────────────────────────────────────────────
exports.approveTimesheet = onCall({ region: REGION }, async (req) => {
  if (!req.auth) throw new HttpsError('unauthenticated', 'Not signed in.');
  if (!['admin', 'hr_planning'].includes(req.auth.token.role))
    throw new HttpsError('permission-denied', 'Insufficient permissions.');
  const { userId, month, year } = req.data;
  const start = `${year}-${String(month).padStart(2, '0')}-01`;
  const end   = `${year}-${String(month).padStart(2, '0')}-31`;
  const snap  = await db.collection('hours')
    .where('userId', '==', userId).where('date', '>=', start).where('date', '<=', end)
    .where('status', '==', 'pending').get();
  const batch = db.batch();
  snap.docs.forEach(d => batch.update(d.ref, {
    status: 'approved', approvedBy: req.auth.uid,
    approvedAt: FieldValue.serverTimestamp(),
  }));
  await batch.commit();
  return { approvedCount: snap.size };
});

// ── getOrgUsers ───────────────────────────────────────────────────────────
exports.getOrgUsers = onCall({ region: REGION }, async (req) => {
  if (!req.auth) throw new HttpsError('unauthenticated', 'Not signed in.');
  const { orgId, role } = req.auth.token;
  if (!['admin', 'hr_planning'].includes(role))
    throw new HttpsError('permission-denied', 'Insufficient permissions.');
  const snap = await db.collection('users')
    .where('orgId', '==', orgId).where('active', '==', true).orderBy('name').get();
  return {
    users: snap.docs.map(d => ({
      userId: d.id, name: d.data().name, email: d.data().email,
      role: d.data().role, createdAt: d.data().createdAt?.toDate?.()?.toISOString(),
    })),
  };
});

// ── getOrgData / refreshClaims / regenerateEmployeeCode / linkToEmployer ──
// (unchanged from previous version)

exports.getOrgData = onCall({ region: REGION }, async (req) => {
  if (!req.auth) throw new HttpsError('unauthenticated', 'Not signed in.');
  const orgDoc = await db.collection('organizations').doc(req.auth.token.orgId).get();
  if (!orgDoc.exists) throw new HttpsError('not-found', 'Not found.');
  const d = orgDoc.data();
  return {
    orgId: orgDoc.id, name: d.name, type: d.type, plan: d.plan,
    companyCode: d.companyCode, employeeCode: d.employeeCode,
    subscriptionStatus: d.subscriptionStatus,
    trialEndsAt: d.trialEndsAt?.toDate?.()?.toISOString(),
    employeeCount: d.employeeCount,
  };
});

exports.refreshClaims = onCall({ region: REGION }, async (req) => {
  if (!req.auth) throw new HttpsError('unauthenticated', 'Not signed in.');
  const userDoc = await db.collection('users').doc(req.auth.uid).get();
  if (!userDoc.exists) throw new HttpsError('not-found', 'User not found.');
  const { orgId, orgType, role, name } = userDoc.data();
  await auth.setCustomUserClaims(req.auth.uid, { orgId, orgType, role, name });
  return { orgId, orgType, role, name };
});

exports.regenerateEmployeeCode = onCall({ region: REGION }, async (req) => {
  if (!req.auth) throw new HttpsError('unauthenticated', 'Not signed in.');
  if (req.auth.token.role !== 'admin') throw new HttpsError('permission-denied', 'Admins only.');
  const employeeCode = await uniqueCode('employeeCode', 'EMP');
  await db.collection('organizations').doc(req.auth.token.orgId).update({ employeeCode });
  return { employeeCode };
});

exports.storeFcmToken = onCall({ region: REGION }, async (req) => {
  if (!req.auth) throw new HttpsError('unauthenticated', 'Not signed in.');
  const { token } = req.data;
  if (!token) throw new HttpsError('invalid-argument', 'Missing token.');
  await db.collection('users').doc(req.auth.uid).update({ fcmToken: token });
  return { success: true };
});
