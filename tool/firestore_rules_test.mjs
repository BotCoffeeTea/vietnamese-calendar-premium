// Bộ test Firestore Security Rules chạy với Firebase Emulator Suite.
//
// Chạy cục bộ hoặc trong CI (xem .github/workflows/firebase-emulator.yml):
//
//   firebase emulators:exec --project demo-lichviet --only auth,firestore \
//     "node --test tool/firestore_rules_test.mjs"

import test, { after, before, beforeEach } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import {
  collection,
  deleteDoc,
  doc,
  getDoc,
  getDocs,
  query,
  setDoc,
  where,
} from 'firebase/firestore';

const PROJECT_ID = 'demo-lichviet';
const ALICE = 'alice';
const BOB = 'bob';
const VAULT_ID = 'vault-alice-1';
const OTHER_VAULT_ID = 'vault-bob-1';
const DEVICE_ID = 'device-alice-1';
const OTHER_DEVICE_ID = 'device-alice-2';
const JOINER_DEVICE_ID = 'device-joiner-1';
const LINK_ID = '0123456789abcdef0123456789abcdef';
const RECORD_ID = 'event_event-1';
const RECORD_UUID = '00000000-0000-5000-8000-000000000001';
const NOW = Date.UTC(2026, 0, 1);
const TEN_MINUTES = 10 * 60 * 1000;

const KEY_ENVELOPE = {
  algorithm: 'x25519-hkdf-sha256-aes-256-gcm-v1',
  nonce: 'A'.repeat(16),
  ciphertext: 'A'.repeat(44),
  mac: 'A'.repeat(24),
};
const RECOVERY_ENVELOPE = {
  algorithm: 'hkdf-sha256-aes-256-gcm-recovery-v1',
  nonce: 'A'.repeat(16),
  ciphertext: 'A'.repeat(44),
  mac: 'A'.repeat(24),
};
const ROTATED_KEY_ENVELOPE = {
  algorithm: 'x25519-hkdf-sha256-aes-256-gcm-v1',
  nonce: 'B'.repeat(16),
  ciphertext: 'A'.repeat(44),
  mac: 'A'.repeat(24),
};
const ROTATED_RECOVERY_ENVELOPE = {
  algorithm: 'hkdf-sha256-aes-256-gcm-recovery-v1',
  nonce: 'B'.repeat(16),
  ciphertext: 'A'.repeat(44),
  mac: 'A'.repeat(24),
};

let testEnv;

const userPath = (uid) => `users/${uid}`;
const vaultPath = (uid, vaultId = VAULT_ID) => `users/${uid}/vaults/${vaultId}`;
const devicePath = (uid, deviceId, vaultId = VAULT_ID) =>
  `${vaultPath(uid, vaultId)}/devices/${deviceId}`;
const recordPath = (uid, recordId = RECORD_ID, vaultId = VAULT_ID) =>
  `${vaultPath(uid, vaultId)}/records/${recordId}`;
const metadataPath = (uid, deviceId = DEVICE_ID, vaultId = VAULT_ID) =>
  `${vaultPath(uid, vaultId)}/syncMetadata/${deviceId}`;
const linkPath = (uid, linkId = LINK_ID, vaultId = VAULT_ID) =>
  `${vaultPath(uid, vaultId)}/links/${linkId}`;

function validVault(overrides = {}) {
  return {
    schemaVersion: 1,
    cryptoVersion: 'aes-256-gcm-v1',
    encryptedKeyEnvelope: KEY_ENVELOPE,
    keyEnvelopeVersion: 1,
    createdAt: NOW,
    updatedAt: NOW,
    createdByDeviceId: DEVICE_ID,
    ...overrides,
  };
}

function validDevice(overrides = {}) {
  return {
    deviceId: DEVICE_ID,
    deviceName: 'Điện thoại Alice',
    identityPublicKey: 'A'.repeat(44),
    exchangePublicKey: 'B'.repeat(44),
    createdAt: NOW,
    lastSeenAt: NOW,
    revokedAt: null,
    encryptedKeyEnvelope: KEY_ENVELOPE,
    keyEnvelopeWrappedBy: DEVICE_ID,
    ...overrides,
  };
}

function validRecord(overrides = {}) {
  return {
    uuid: RECORD_UUID,
    schemaVersion: 1,
    recordType: 'event',
    revision: 1,
    updatedAt: NOW,
    deviceId: DEVICE_ID,
    deletedAt: null,
    tombstone: 0,
    cryptoVersion: 'aes-256-gcm-v1',
    ciphertext: 'ZW5jcnlwdGVk',
    nonce: 'bm9uY2U=',
    ...overrides,
  };
}

function validMetadata(overrides = {}) {
  return {
    lastRevision: 1,
    schemaVersion: 1,
    updatedAt: NOW,
    ...overrides,
  };
}

function validLink(overrides = {}) {
  return {
    linkId: LINK_ID,
    codeHash: 'b'.repeat(64),
    createdByDeviceId: DEVICE_ID,
    createdAt: NOW,
    expiresAt: NOW + TEN_MINUTES,
    attemptsLeft: 5,
    revision: 1,
    usedAt: null,
    joinerDeviceId: null,
    joinerDeviceName: null,
    joinerIdentityPublicKey: null,
    joinerExchangePublicKey: null,
    challenge: null,
    approverDeviceId: null,
    signature: null,
    encryptedKeyEnvelope: null,
    approvedAt: null,
    approvalNonce: null,
    ...overrides,
  };
}

function joinedLink(overrides = {}) {
  return validLink({
    attemptsLeft: 4,
    revision: 2,
    joinerDeviceId: JOINER_DEVICE_ID,
    joinerDeviceName: 'Điện thoại mới',
    joinerIdentityPublicKey: 'C'.repeat(44),
    joinerExchangePublicKey: 'D'.repeat(44),
    challenge: 'a'.repeat(64),
    ...overrides,
  });
}

function approvedLink(overrides = {}) {
  return joinedLink({
    revision: 3,
    approverDeviceId: DEVICE_ID,
    signature: 'A'.repeat(88),
    encryptedKeyEnvelope: KEY_ENVELOPE,
    approvedAt: NOW + 1000,
    approvalNonce: 'e'.repeat(32),
    ...overrides,
  });
}

function withoutField(data, field) {
  const copy = { ...data };
  delete copy[field];
  return copy;
}

async function seedAll(entries) {
  await testEnv.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();
    for (const [path, data] of entries) {
      await setDoc(doc(db, path), data);
    }
  });
}

async function seedVault(uid = ALICE, vaultId = VAULT_ID) {
  await seedAll([[vaultPath(uid, vaultId), validVault()]]);
}

async function seedVaultAndDevice(
  uid = ALICE,
  vaultId = VAULT_ID,
  deviceId = DEVICE_ID,
) {
  await seedAll([
    [vaultPath(uid, vaultId), validVault()],
    [devicePath(uid, deviceId, vaultId), validDevice({ deviceId })],
  ]);
}

function dbFor(uid) {
  return testEnv.authenticatedContext(uid).firestore();
}

before(async () => {
  testEnv = await initializeTestEnvironment({
    projectId: PROJECT_ID,
    firestore: {
      host: '127.0.0.1',
      port: 8080,
      rules: readFileSync('firestore.rules', 'utf8'),
    },
  });
});

beforeEach(async () => {
  await testEnv.clearFirestore();
});

after(async () => {
  await testEnv.cleanup();
});

test('chưa đăng nhập thì không đọc/ghi được dữ liệu', async () => {
  await seedVaultAndDevice();
  const db = testEnv.unauthenticatedContext().firestore();

  await assertFails(getDoc(doc(db, vaultPath(ALICE))));
  await assertFails(getDoc(doc(db, recordPath(ALICE))));
  await assertFails(setDoc(doc(db, userPath(ALICE)), { schemaVersion: 1 }));
  await assertFails(
    setDoc(doc(db, recordPath(ALICE, 'event_event-2')), validRecord()),
  );
});

test('chủ UID đọc/ghi được tài liệu hợp lệ của mình', async () => {
  const db = dbFor(ALICE);

  await assertSucceeds(setDoc(doc(db, userPath(ALICE)), { schemaVersion: 1 }));
  await assertSucceeds(setDoc(doc(db, vaultPath(ALICE)), validVault()));
  await assertSucceeds(setDoc(doc(db, devicePath(ALICE, DEVICE_ID)), validDevice()));
  await assertSucceeds(setDoc(doc(db, recordPath(ALICE)), validRecord()));
  await assertSucceeds(setDoc(doc(db, metadataPath(ALICE)), validMetadata()));
  await assertSucceeds(setDoc(doc(db, linkPath(ALICE)), validLink()));

  await assertSucceeds(getDoc(doc(db, vaultPath(ALICE))));
  await assertSucceeds(getDoc(doc(db, devicePath(ALICE, DEVICE_ID))));
  await assertSucceeds(getDoc(doc(db, recordPath(ALICE))));
  await assertSucceeds(getDoc(doc(db, metadataPath(ALICE))));
  await assertSucceeds(getDoc(doc(db, linkPath(ALICE))));
});

test('không đọc/ghi được dữ liệu của UID khác', async () => {
  await seedVaultAndDevice(ALICE, VAULT_ID, DEVICE_ID);
  await seedAll([[recordPath(ALICE), validRecord()]]);
  const aliceDb = dbFor(ALICE);
  const bobDb = dbFor(BOB);

  await assertFails(getDoc(doc(bobDb, vaultPath(ALICE))));
  await assertFails(getDoc(doc(bobDb, recordPath(ALICE))));
  await assertFails(getDoc(doc(bobDb, userPath(ALICE))));
  await assertFails(
    setDoc(doc(bobDb, recordPath(ALICE, 'event_event-3')), validRecord()),
  );
  await assertFails(
    setDoc(doc(bobDb, devicePath(ALICE, 'device-bob-1')), validDevice({
      deviceId: 'device-bob-1',
    })),
  );
  await assertFails(getDoc(doc(aliceDb, vaultPath(BOB, OTHER_VAULT_ID))));
});

test('vault sai kiểu, thiếu trường hoặc thừa trường bị từ chối', async () => {
  const db = dbFor(ALICE);
  const path = vaultPath(ALICE);

  await assertFails(
    setDoc(doc(db, path), validVault({ schemaVersion: '1' })),
  );
  await assertFails(
    setDoc(doc(db, path), withoutField(validVault(), 'createdByDeviceId')),
  );
  await assertFails(
    setDoc(doc(db, path), { ...validVault(), extraField: true }),
  );
  await assertFails(
    setDoc(doc(db, path), validVault({ cryptoVersion: 'aes-128-cbc' })),
  );
  await assertFails(
    setDoc(doc(db, path), validVault({
      encryptedKeyEnvelope: {
        ...KEY_ENVELOPE,
        algorithm: 'xchacha20-poly1305-v1',
      },
    })),
  );
  await assertFails(
    setDoc(doc(db, path), validVault({ createdAt: NOW, updatedAt: NOW - 1 })),
  );
});

test('device sai kiểu, thiếu trường hoặc quá kích thước bị từ chối', async () => {
  await seedVault();
  const db = dbFor(ALICE);
  const path = devicePath(ALICE, DEVICE_ID);

  await assertFails(
    setDoc(doc(db, path), validDevice({ deviceName: 'x'.repeat(129) })),
  );
  await assertFails(
    setDoc(doc(db, path), validDevice({ identityPublicKey: 'không-base64!' })),
  );
  await assertFails(
    setDoc(doc(db, path), withoutField(validDevice(), 'createdAt')),
  );
  await assertFails(
    setDoc(doc(db, path), { ...validDevice(), extraField: 1 }),
  );
  await assertFails(
    setDoc(doc(db, path), validDevice({ deviceId: 'device-khac' })),
  );
  await assertFails(
    setDoc(doc(db, path), validDevice({ lastSeenAt: NOW - 1 })),
  );
});

test('record sai kiểu, thiếu trường, thừa trường hoặc quá kích thước bị từ chối', async () => {
  await seedVaultAndDevice();
  const db = dbFor(ALICE);
  const path = recordPath(ALICE);

  await assertFails(setDoc(doc(db, path), validRecord({ revision: '1' })));
  await assertFails(setDoc(doc(db, path), withoutField(validRecord(), 'nonce')));
  await assertFails(
    setDoc(doc(db, path), { ...validRecord(), extraField: 1 }),
  );
  await assertFails(
    setDoc(doc(db, path), validRecord({ cryptoVersion: 'aes-256-cbc-v1' })),
  );
  await assertFails(
    setDoc(doc(db, path), validRecord({ recordType: 'unknown' })),
  );
  await assertFails(
    setDoc(doc(db, path), validRecord({ ciphertext: 'A'.repeat(200001) })),
  );
  await assertFails(
    setDoc(doc(db, path), validRecord({ tombstone: 1, deletedAt: null })),
  );
  await assertFails(
    setDoc(doc(db, path), validRecord({ deletedAt: 'hôm qua' })),
  );
  await assertFails(
    setDoc(doc(db, path), validRecord({ uuid: 'không-phải-uuid' })),
  );
  await assertFails(
    setDoc(doc(db, recordPath(ALICE, 'note_event-1')), validRecord()),
  );
  await assertFails(
    setDoc(doc(db, recordPath(ALICE, 'reminder_event-1')), validRecord()),
  );
  await assertFails(
    setDoc(
      doc(db, recordPath(ALICE, 'prayer_personal-1234')),
      validRecord({ recordType: 'event' }),
    ),
  );
});

test('bài văn khấn riêng dùng recordType prayer và tiền tố prayer_', async () => {
  await seedVaultAndDevice();
  const db = dbFor(ALICE);
  const path = recordPath(ALICE, 'prayer_personal-1234');
  const prayer = validRecord({
    recordType: 'prayer',
    uuid: '00000000-0000-5000-8000-000000000005',
  });

  await assertFails(
    setDoc(
      doc(db, recordPath(ALICE, 'event_prayer-1234')),
      prayer,
    ),
  );
  await assertFails(
    setDoc(
      doc(db, path),
      { ...prayer, recordType: 'prayer', extraField: 1 },
    ),
  );
  await assertSucceeds(setDoc(doc(db, path), prayer));
  await assertFails(
    setDoc(
      doc(db, path),
      { ...prayer, recordType: 'event', uuid: '00000000-0000-5000-8000-000000000006' },
    ),
  );
  await assertSucceeds(
    setDoc(
      doc(db, path),
      {
        ...prayer,
        revision: 2,
        updatedAt: NOW + 1,
        deletedAt: NOW + 1,
        tombstone: 1,
      },
    ),
  );
});

test('record tombstone và deletedAt phải nhất quán', async () => {
  await seedVaultAndDevice();
  const db = dbFor(ALICE);

  await assertSucceeds(
    setDoc(
      doc(db, recordPath(ALICE)),
      validRecord({ deletedAt: NOW + 1, tombstone: 1 }),
    ),
  );
});

test('syncMetadata sai kiểu hoặc thiếu trường bị từ chối', async () => {
  await seedVaultAndDevice();
  const db = dbFor(ALICE);
  const path = metadataPath(ALICE);

  await assertFails(
    setDoc(doc(db, path), validMetadata({ lastRevision: '1' })),
  );
  await assertFails(
    setDoc(doc(db, path), withoutField(validMetadata(), 'updatedAt')),
  );
  await assertFails(
    setDoc(doc(db, path), { ...validMetadata(), extraField: true }),
  );
  await assertFails(
    setDoc(doc(db, path), validMetadata({ lastRevision: -1 })),
  );
});

test('không sửa được trường quản trị/quyền sở hữu của vault', async () => {
  await seedAll([[vaultPath(ALICE), validVault()]]);
  const db = dbFor(ALICE);
  const path = vaultPath(ALICE);

  await assertFails(
    setDoc(
      doc(db, path),
      validVault({ createdByDeviceId: OTHER_DEVICE_ID, updatedAt: NOW + 1 }),
    ),
  );
  await assertFails(
    setDoc(doc(db, path), validVault({ createdAt: NOW + 1, updatedAt: NOW + 1 })),
  );
  await assertFails(
    setDoc(doc(db, path), validVault({ schemaVersion: 2, updatedAt: NOW + 1 })),
  );
  await assertFails(
    setDoc(
      doc(db, path),
      validVault({ cryptoVersion: 'xchacha20-poly1305-v1', updatedAt: NOW + 1 }),
    ),
  );
  await assertFails(
    setDoc(doc(db, path), validVault({ updatedAt: NOW - 1 })),
  );
  await assertSucceeds(
    setDoc(
      doc(db, path),
      validVault({
        updatedAt: NOW + 1,
        keyEnvelopeVersion: 2,
        recoveryKeyEnvelope: RECOVERY_ENVELOPE,
        recoveryKeyVersion: 1,
        recoveryKeyUpdatedAt: NOW + 1,
      }),
    ),
  );
});

test('khóa khôi phục chỉ được bỏ/đổi qua xoay khóa có tăng phiên bản', async () => {
  const vaultWithRecovery = validVault({
    recoveryKeyEnvelope: RECOVERY_ENVELOPE,
    recoveryKeyVersion: 1,
    recoveryKeyUpdatedAt: NOW,
  });
  await seedAll([[vaultPath(ALICE), vaultWithRecovery]]);
  const db = dbFor(ALICE);
  const path = vaultPath(ALICE);

  await assertFails(
    setDoc(
      doc(db, path),
      validVault({ updatedAt: NOW + 1, keyEnvelopeVersion: 2 }),
    ),
  );
  await assertFails(
    setDoc(
      doc(db, path),
      validVault({
        updatedAt: NOW + 1,
        keyEnvelopeVersion: 2,
        recoveryKeyEnvelope: RECOVERY_ENVELOPE,
        recoveryKeyVersion: 1,
        recoveryKeyUpdatedAt: NOW + 1,
      }),
    ),
  );
  await assertSucceeds(
    setDoc(
      doc(db, path),
      validVault({
        updatedAt: NOW + 2,
        keyEnvelopeVersion: 2,
        recoveryKeyEnvelope: ROTATED_RECOVERY_ENVELOPE,
        recoveryKeyVersion: 2,
        recoveryKeyUpdatedAt: NOW + 2,
      }),
    ),
  );
});

test('không sửa được danh tính thiết bị; bỏ thu hồi cần envelope mới và thiết bị đang hoạt động', async () => {
  await seedVaultAndDevice();
  const db = dbFor(ALICE);
  const path = devicePath(ALICE, DEVICE_ID);

  await assertSucceeds(
    setDoc(doc(db, path), { deviceName: 'Tên mới' }, { merge: true }),
  );
  await assertFails(
    setDoc(doc(db, path), validDevice({ identityPublicKey: 'Z'.repeat(44) })),
  );
  await assertFails(
    setDoc(doc(db, path), validDevice({ exchangePublicKey: 'Z'.repeat(44) })),
  );
  await assertFails(
    setDoc(doc(db, path), validDevice({ createdAt: NOW + 1 })),
  );
  await assertFails(
    setDoc(doc(db, path), validDevice({ lastSeenAt: NOW - 1 })),
  );
  await assertSucceeds(
    setDoc(
      doc(db, path),
      validDevice({ revokedAt: NOW + 1, lastSeenAt: NOW + 1 }),
    ),
  );
  await assertFails(
    setDoc(
      doc(db, path),
      withoutField(
        withoutField(
          validDevice({ revokedAt: null, lastSeenAt: NOW + 2 }),
          'encryptedKeyEnvelope',
        ),
        'keyEnvelopeWrappedBy',
      ),
    ),
  );
  await assertSucceeds(
    setDoc(
      doc(db, path),
      validDevice({ revokedAt: NOW + 1, lastSeenAt: NOW + 2 }),
    ),
  );
  // Thiết bị bị thu hồi không sửa được envelope/khóa của chính mình.
  await assertFails(
    setDoc(
      doc(db, path),
      validDevice({
        revokedAt: NOW + 1,
        lastSeenAt: NOW + 3,
        encryptedKeyEnvelope: ROTATED_KEY_ENVELOPE,
        keyEnvelopeWrappedBy: DEVICE_ID,
      }),
    ),
  );
  // Thiết bị bị thu hồi tự đặt lại revokedAt: null khi chưa có thiết bị đang
  // hoạt động khác xác minh lại thì bị từ chối.
  await assertFails(
    setDoc(
      doc(db, path),
      validDevice({
        revokedAt: null,
        lastSeenAt: NOW + 3,
        encryptedKeyEnvelope: ROTATED_KEY_ENVELOPE,
        keyEnvelopeWrappedBy: DEVICE_ID,
      }),
    ),
  );
  // Có thiết bị đang hoạt động khác nhưng thiếu envelope mới cũng bị từ chối.
  await seedAll([
    [
      devicePath(ALICE, OTHER_DEVICE_ID),
      validDevice({ deviceId: OTHER_DEVICE_ID }),
    ],
  ]);
  await assertFails(
    setDoc(
      doc(db, path),
      validDevice({
        revokedAt: null,
        lastSeenAt: NOW + 3,
        keyEnvelopeWrappedBy: OTHER_DEVICE_ID,
        restoredAt: NOW + 3,
        restoredByDeviceId: OTHER_DEVICE_ID,
      }),
    ),
  );
  // Chính thiết bị bị thu hồi không tự nhận là thiết bị xác minh lại.
  await assertFails(
    setDoc(
      doc(db, path),
      validDevice({
        revokedAt: null,
        lastSeenAt: NOW + 3,
        encryptedKeyEnvelope: ROTATED_KEY_ENVELOPE,
        keyEnvelopeWrappedBy: DEVICE_ID,
        restoredAt: NOW + 3,
        restoredByDeviceId: DEVICE_ID,
      }),
    ),
  );
  // Thiết bị đang hoạt động khác bọc envelope mới và ghi trường đánh dấu.
  await assertSucceeds(
    setDoc(
      doc(db, path),
      validDevice({
        revokedAt: null,
        lastSeenAt: NOW + 3,
        encryptedKeyEnvelope: ROTATED_KEY_ENVELOPE,
        keyEnvelopeWrappedBy: OTHER_DEVICE_ID,
        restoredAt: NOW + 3,
        restoredByDeviceId: OTHER_DEVICE_ID,
      }),
    ),
  );
  await assertSucceeds(
    setDoc(
      doc(db, path),
      validDevice({
        revokedAt: null,
        lastSeenAt: NOW + 4,
        encryptedKeyEnvelope: ROTATED_KEY_ENVELOPE,
        keyEnvelopeWrappedBy: OTHER_DEVICE_ID,
        restoredAt: NOW + 3,
        restoredByDeviceId: OTHER_DEVICE_ID,
      }),
    ),
  );
});

test('thiết bị bị thu hồi không sửa được envelope của thiết bị khác', async () => {
  await seedAll([
    [vaultPath(ALICE), validVault()],
    [
      devicePath(ALICE, DEVICE_ID),
      validDevice({ revokedAt: NOW + 1, lastSeenAt: NOW + 1 }),
    ],
    [
      devicePath(ALICE, OTHER_DEVICE_ID),
      validDevice({ deviceId: OTHER_DEVICE_ID, lastSeenAt: NOW + 1 }),
    ],
  ]);
  const db = dbFor(ALICE);
  const otherPath = devicePath(ALICE, OTHER_DEVICE_ID);

  await assertFails(
    setDoc(
      doc(db, otherPath),
      validDevice({
        deviceId: OTHER_DEVICE_ID,
        lastSeenAt: NOW + 2,
        encryptedKeyEnvelope: ROTATED_KEY_ENVELOPE,
        keyEnvelopeWrappedBy: DEVICE_ID,
      }),
    ),
  );
  await assertFails(
    setDoc(
      doc(db, otherPath),
      validDevice({
        deviceId: OTHER_DEVICE_ID,
        lastSeenAt: NOW + 2,
        encryptedKeyEnvelope: ROTATED_KEY_ENVELOPE,
        keyEnvelopeWrappedBy: 'device-missing',
      }),
    ),
  );
  await seedAll([
    [
      devicePath(ALICE, JOINER_DEVICE_ID),
      validDevice({ deviceId: JOINER_DEVICE_ID }),
    ],
  ]);
  await assertSucceeds(
    setDoc(
      doc(db, otherPath),
      validDevice({
        deviceId: OTHER_DEVICE_ID,
        lastSeenAt: NOW + 2,
        encryptedKeyEnvelope: ROTATED_KEY_ENVELOPE,
        keyEnvelopeWrappedBy: JOINER_DEVICE_ID,
      }),
    ),
  );
});

test('không sửa uuid, recordType, schemaVersion và revision phải tăng đúng 1', async () => {
  await seedVaultAndDevice();
  await seedAll([[recordPath(ALICE), validRecord()]]);
  const db = dbFor(ALICE);
  const path = recordPath(ALICE);

  await assertSucceeds(
    setDoc(doc(db, path), validRecord({ revision: 2, updatedAt: NOW + 1 })),
  );
  await assertFails(
    setDoc(doc(db, path), validRecord({ revision: 4, updatedAt: NOW + 2 })),
  );
  await assertFails(
    setDoc(doc(db, path), validRecord({ revision: 2, updatedAt: NOW + 2 })),
  );
  await assertFails(
    setDoc(
      doc(db, path),
      validRecord({
        revision: 3,
        updatedAt: NOW + 3,
        uuid: '00000000-0000-5000-8000-000000000099',
      }),
    ),
  );
  await assertFails(
    setDoc(
      doc(db, path),
      validRecord({ revision: 3, updatedAt: NOW + 4, recordType: 'note' }),
    ),
  );
  await assertSucceeds(
    setDoc(
      doc(db, path),
      validRecord({
        revision: 3,
        updatedAt: NOW + 5,
        deletedAt: NOW + 5,
        tombstone: 1,
      }),
    ),
  );
  // updatedAt không được lùi; deletedAt phải hợp lệ và không được lùi.
  await assertFails(
    setDoc(
      doc(db, path),
      validRecord({ revision: 4, updatedAt: NOW + 4 }),
    ),
  );
  await assertSucceeds(
    setDoc(
      doc(db, path),
      validRecord({
        revision: 4,
        updatedAt: NOW + 6,
        deletedAt: null,
        tombstone: 0,
      }),
    ),
  );
  await assertFails(
    setDoc(
      doc(db, path),
      validRecord({
        revision: 5,
        updatedAt: NOW + 7,
        deletedAt: NOW + 8,
        tombstone: 1,
      }),
    ),
  );
  await assertSucceeds(
    setDoc(
      doc(db, path),
      validRecord({
        revision: 5,
        updatedAt: NOW + 8,
        deletedAt: NOW + 7,
        tombstone: 1,
      }),
    ),
  );
  await assertFails(
    setDoc(
      doc(db, path),
      validRecord({
        revision: 6,
        updatedAt: NOW + 9,
        deletedAt: NOW + 6,
        tombstone: 1,
      }),
    ),
  );
});

test('record và syncMetadata cần vault và thiết bị tồn tại, chưa bị thu hồi', async () => {
  const db = dbFor(ALICE);

  await seedVault();
  await assertFails(setDoc(doc(db, recordPath(ALICE)), validRecord()));
  await assertFails(
    setDoc(doc(db, metadataPath(ALICE)), validMetadata()),
  );

  await seedAll([
    [
      devicePath(ALICE, DEVICE_ID),
      validDevice({ revokedAt: NOW + 1, lastSeenAt: NOW + 1 }),
    ],
  ]);
  await assertFails(setDoc(doc(db, recordPath(ALICE)), validRecord()));
  await assertFails(
    setDoc(doc(db, metadataPath(ALICE)), validMetadata()),
  );

  await seedAll([[devicePath(ALICE, DEVICE_ID), validDevice()]]);
  await assertSucceeds(setDoc(doc(db, recordPath(ALICE)), validRecord()));
  await assertSucceeds(
    setDoc(doc(db, metadataPath(ALICE)), validMetadata()),
  );
});

test('device và link cần vault tồn tại và thiết bị tạo hợp lệ', async () => {
  const db = dbFor(ALICE);

  await assertFails(
    setDoc(doc(db, devicePath(ALICE, DEVICE_ID)), validDevice()),
  );
  await assertFails(
    setDoc(doc(db, linkPath(ALICE)), validLink()),
  );

  await seedVault();
  await assertFails(
    setDoc(doc(db, linkPath(ALICE)), validLink()),
  );

  await seedAll([[devicePath(ALICE, DEVICE_ID), validDevice()]]);
  await assertSucceeds(setDoc(doc(db, linkPath(ALICE)), validLink()));
});

test('xóa tài liệu của chính mình được phép, UID khác thì không', async () => {
  await seedVaultAndDevice();
  await seedAll([[recordPath(ALICE), validRecord()]]);
  const aliceDb = dbFor(ALICE);
  const bobDb = dbFor(BOB);

  await assertFails(deleteDoc(doc(bobDb, recordPath(ALICE))));
  await assertSucceeds(deleteDoc(doc(aliceDb, recordPath(ALICE))));
  await assertSucceeds(deleteDoc(doc(aliceDb, devicePath(ALICE, DEVICE_ID))));
  await assertSucceeds(deleteDoc(doc(aliceDb, vaultPath(ALICE))));
});

test('tạo mã liên kết: TTL, số lượt thử và trạng thái ban đầu phải đúng', async () => {
  await seedVaultAndDevice();
  const db = dbFor(ALICE);
  const path = linkPath(ALICE);

  await assertFails(
    setDoc(doc(db, path), validLink({ expiresAt: NOW + TEN_MINUTES + 1 })),
  );
  await assertFails(
    setDoc(doc(db, path), validLink({ expiresAt: NOW })),
  );
  await assertFails(setDoc(doc(db, path), validLink({ attemptsLeft: 4 })));
  await assertFails(
    setDoc(doc(db, path), validLink({ attemptsLeft: 6 })),
  );
  await assertFails(
    setDoc(doc(db, path), validLink({ usedAt: NOW + 1 })),
  );
  await assertFails(
    setDoc(doc(db, path), validLink({ codeHash: 'không-phải-sha256' })),
  );
  await assertFails(
    setDoc(doc(db, path), validLink({ linkId: 'link-khác' })),
  );
  await assertFails(
    setDoc(
      doc(db, path),
      validLink({
        joinerDeviceId: JOINER_DEVICE_ID,
      }),
    ),
  );
  await assertFails(setDoc(doc(db, path), validLink({ revision: 2 })));
  await assertFails(setDoc(doc(db, path), validLink({ revision: 0 })));
  await assertFails(
    setDoc(doc(db, path), validLink({ approvalNonce: 'e'.repeat(32) })),
  );
  await assertSucceeds(setDoc(doc(db, path), validLink()));
});

test('cập nhật mã liên kết: revision phải tăng đúng 1', async () => {
  await seedVaultAndDevice();
  await seedAll([[linkPath(ALICE), validLink()]]);
  const db = dbFor(ALICE);
  const path = linkPath(ALICE);

  await assertFails(setDoc(doc(db, path), validLink({ attemptsLeft: 4 })));
  await assertFails(
    setDoc(doc(db, path), validLink({ attemptsLeft: 4, revision: 3 })),
  );
  await assertSucceeds(
    setDoc(doc(db, path), validLink({ attemptsLeft: 4, revision: 2 })),
  );
  await assertSucceeds(setDoc(doc(db, path), joinedLink({ revision: 3 })));
});

test('nhập mã: gắn thiết bị mới và giảm số lượt thử; không tăng lượt thử', async () => {
  await seedVaultAndDevice();
  await seedAll([[linkPath(ALICE), validLink()]]);
  const db = dbFor(ALICE);
  const path = linkPath(ALICE);

  await assertSucceeds(setDoc(doc(db, path), joinedLink()));
  await assertFails(
    setDoc(doc(db, path), joinedLink({ revision: 3, attemptsLeft: 5 })),
  );
  await assertFails(
    setDoc(
      doc(db, path),
      joinedLink({
        revision: 3,
        joinerDeviceId: 'device-joiner-2',
        joinerDeviceName: 'Đổi tên',
      }),
    ),
  );
  await assertFails(
    setDoc(
      doc(db, path),
      joinedLink({ revision: 3, challenge: null }),
    ),
  );
});

test('mã sai được giảm lượt thử nhưng không xuống dưới 0', async () => {
  await seedVaultAndDevice();
  await seedAll([[linkPath(ALICE), validLink({ attemptsLeft: 1 })]]);
  const db = dbFor(ALICE);
  const path = linkPath(ALICE);

  await assertSucceeds(
    setDoc(doc(db, path), validLink({ attemptsLeft: 0, revision: 2 })),
  );
  await assertFails(
    setDoc(doc(db, path), validLink({ attemptsLeft: -1, revision: 3 })),
  );
});

test('xác nhận liên kết cần thiết bị xác nhận đang hoạt động', async () => {
  await seedVaultAndDevice();
  await seedAll([[linkPath(ALICE), joinedLink()]]);
  const db = dbFor(ALICE);
  const path = linkPath(ALICE);

  await assertFails(
    setDoc(
      doc(db, path),
      approvedLink({ approverDeviceId: 'device-missing' }),
    ),
  );
  await seedAll([
    [
      devicePath(ALICE, OTHER_DEVICE_ID),
      validDevice({
        deviceId: OTHER_DEVICE_ID,
        revokedAt: NOW + 1,
        lastSeenAt: NOW + 1,
      }),
    ],
  ]);
  await assertFails(
    setDoc(
      doc(db, path),
      approvedLink({ approverDeviceId: OTHER_DEVICE_ID }),
    ),
  );
  await assertSucceeds(setDoc(doc(db, path), approvedLink()));
  await assertFails(
    setDoc(
      doc(db, path),
      approvedLink({ revision: 4, signature: 'B'.repeat(88) }),
    ),
  );
  await assertFails(
    setDoc(
      doc(db, path),
      approvedLink({ revision: 4, approverDeviceId: OTHER_DEVICE_ID }),
    ),
  );
  await assertFails(
    setDoc(
      doc(db, path),
      approvedLink({ revision: 4, approvalNonce: 'f'.repeat(32) }),
    ),
  );
  await assertFails(
    setDoc(doc(db, path), approvedLink({ revision: 4, approvalNonce: null })),
  );
  // Xác nhận lần đầu phải kèm nonce một lần.
  await seedAll([[linkPath(ALICE), joinedLink()]]);
  await assertFails(
    setDoc(doc(db, path), approvedLink({ approvalNonce: null })),
  );
  await assertSucceeds(setDoc(doc(db, path), approvedLink()));
});

test('dùng mã: cần đã xác nhận và thiết bị mới đã đăng ký', async () => {
  await seedVaultAndDevice();
  await seedAll([[linkPath(ALICE), approvedLink()]]);
  const db = dbFor(ALICE);
  const path = linkPath(ALICE);
  const used = approvedLink({ revision: 4, usedAt: NOW + 2000 });

  await assertFails(setDoc(doc(db, path), used));

  await seedAll([
    [
      devicePath(ALICE, JOINER_DEVICE_ID),
      validDevice({ deviceId: JOINER_DEVICE_ID, deviceName: 'Điện thoại mới' }),
    ],
  ]);
  await assertSucceeds(setDoc(doc(db, path), used));
  await assertFails(
    setDoc(doc(db, path), approvedLink({ revision: 5, usedAt: NOW + 3000 })),
  );
});

test('không dùng mã liên kết khi chưa xác nhận', async () => {
  await seedVaultAndDevice();
  await seedAll([[linkPath(ALICE), joinedLink()]]);
  const db = dbFor(ALICE);
  const path = linkPath(ALICE);

  await assertFails(
    setDoc(
      doc(db, path),
      joinedLink({ revision: 3, usedAt: NOW + 2000 }),
    ),
  );
});

test('tên vault: cho phép đặt/đổi tên, từ chối tên rỗng/quá dài/sai kiểu', async () => {
  const db = dbFor(ALICE);
  const path = vaultPath(ALICE);

  await assertSucceeds(
    setDoc(doc(db, path), validVault({ name: 'Gia đình' })),
  );
  await assertSucceeds(
    setDoc(doc(db, path), validVault({ name: 'Công việc', updatedAt: NOW + 1 })),
  );
  await assertFails(
    setDoc(doc(db, path), validVault({ name: '', updatedAt: NOW + 2 })),
  );
  await assertFails(
    setDoc(
      doc(db, path),
      validVault({ name: 'A'.repeat(81), updatedAt: NOW + 2 }),
    ),
  );
  await assertFails(
    setDoc(
      doc(db, path),
      validVault({ name: 123, updatedAt: NOW + 2 }),
    ),
  );
  await assertSucceeds(
    setDoc(doc(db, path), validVault({ updatedAt: NOW + 2 })),
  );
});

test('nhiều vault dưới cùng UID: tạo, đổi tên, bản ghi riêng và xóa vault', async () => {
  const db = dbFor(ALICE);
  await assertSucceeds(
    setDoc(doc(db, vaultPath(ALICE, VAULT_ID)), validVault({ name: 'Gia đình' })),
  );
  await assertSucceeds(
    setDoc(
      doc(db, vaultPath(ALICE, OTHER_VAULT_ID)),
      validVault({ name: 'Công việc' }),
    ),
  );
  await assertSucceeds(
    setDoc(
      doc(db, devicePath(ALICE, DEVICE_ID, OTHER_VAULT_ID)),
      validDevice(),
    ),
  );
  await assertSucceeds(
    setDoc(
      doc(db, recordPath(ALICE, RECORD_ID, OTHER_VAULT_ID)),
      validRecord(),
    ),
  );
  await assertSucceeds(
    setDoc(
      doc(db, vaultPath(ALICE, OTHER_VAULT_ID)),
      validVault({ name: 'Công việc 2', updatedAt: NOW + 1 }),
    ),
  );
  await assertSucceeds(
    deleteDoc(doc(db, recordPath(ALICE, RECORD_ID, OTHER_VAULT_ID))),
  );
  await assertSucceeds(
    deleteDoc(doc(db, devicePath(ALICE, DEVICE_ID, OTHER_VAULT_ID))),
  );
  await assertSucceeds(
    deleteDoc(doc(db, vaultPath(ALICE, OTHER_VAULT_ID))),
  );
  await assertSucceeds(getDoc(doc(db, vaultPath(ALICE, VAULT_ID))));
});

test('vault và record chấp nhận cryptoVersion v2 (AAD ràng buộc metadata)', async () => {
  const db = dbFor(ALICE);
  await assertSucceeds(
    setDoc(
      doc(db, vaultPath(ALICE, OTHER_VAULT_ID)),
      validVault({ cryptoVersion: 'aes-256-gcm-v2' }),
    ),
  );
  await assertFails(
    setDoc(
      doc(db, vaultPath(ALICE, OTHER_VAULT_ID)),
      validVault({ cryptoVersion: 'aes-128-cbc-v2' }),
    ),
  );

  await seedVaultAndDevice();
  await assertSucceeds(
    setDoc(
      doc(db, recordPath(ALICE)),
      validRecord({ cryptoVersion: 'aes-256-gcm-v2' }),
    ),
  );
  await assertSucceeds(
    setDoc(
      doc(db, recordPath(ALICE, 'event_event-2')),
      validRecord({
        uuid: '00000000-0000-5000-8000-000000000002',
        cryptoVersion: 'xchacha20-poly1305-v2',
      }),
    ),
  );
  await assertFails(
    setDoc(
      doc(db, recordPath(ALICE, 'event_event-3')),
      validRecord({
        uuid: '00000000-0000-5000-8000-000000000003',
        cryptoVersion: 'aes-256-cbc-v2',
      }),
    ),
  );
});

test('truy vấn tăng dần theo updatedAt đọc được bản ghi của mình, UID khác thì không', async () => {
  await seedVaultAndDevice();
  await seedAll([
    [recordPath(ALICE), validRecord()],
    [
      recordPath(ALICE, 'event_event-2'),
      validRecord({
        uuid: '00000000-0000-5000-8000-000000000002',
        updatedAt: NOW + 1000,
      }),
    ],
  ]);
  const aliceDb = dbFor(ALICE);
  const bobDb = dbFor(BOB);
  const recordsRef = collection(dbFor(ALICE), `${vaultPath(ALICE)}/records`);
  const snapshot = await getDocs(
    query(recordsRef, where('updatedAt', '>=', NOW + 500)),
  );
  assert.equal(snapshot.size, 1);
  assert.equal(snapshot.docs[0].id, 'event_event-2');
  await assertFails(
    getDocs(
      query(
        collection(bobDb, `${vaultPath(ALICE)}/records`),
        where('updatedAt', '>=', NOW + 500),
      ),
    ),
  );
  await assertSucceeds(
    getDocs(
      query(
        collection(aliceDb, `${vaultPath(ALICE)}/records`),
        where('updatedAt', '>=', NOW + 500),
      ),
    ),
  );
});

test('tài liệu người dùng của chính mình tối đa 10 trường', async () => {
  const aliceDb = dbFor(ALICE);
  const bobDb = dbFor(BOB);

  const elevenFields = Object.fromEntries(
    Array.from({ length: 11 }, (_, index) => [`field${index}`, index]),
  );
  await assertSucceeds(
    setDoc(doc(aliceDb, userPath(ALICE)), { schemaVersion: 1 }),
  );
  await assertSucceeds(getDoc(doc(aliceDb, userPath(ALICE))));
  await assertFails(setDoc(doc(aliceDb, userPath(ALICE)), elevenFields));
  await assertFails(getDoc(doc(bobDb, userPath(ALICE))));
  await assertFails(setDoc(doc(bobDb, userPath(BOB)), elevenFields));
});
