import test from 'node:test';
import assert from 'node:assert/strict';

import worker from '../worker/src/index.js';

const BASE_URL = 'https://sync.test';
const VAULT_ID = '0123456789abcdef0123456789abcdef';
const OTHER_VAULT_ID = 'fedcba9876543210fedcba9876543210';
const NONCE = Buffer.alloc(12, 1).toString('base64');
const MAC = Buffer.alloc(16, 2).toString('base64');
const SIGNATURE = Buffer.alloc(64, 3).toString('base64');
const WRAPPED_KEY = Buffer.alloc(48, 4).toString('base64');
const RECOVERY_ID = 'ab'.repeat(32);

function bytes(value, fill) {
  return Buffer.alloc(value, fill).toString('base64');
}

// D1 giả trong bộ nhớ: chỉ hỗ trợ đúng các câu lệnh Worker dùng.
function createFakeD1() {
  const tables = {
    sync_devices: new Map(),
    sync_vaults: new Map(),
    sync_vault_members: new Map(),
    sync_links: new Map(),
    sync_recovery: new Map(),
    sync_rate_limits: new Map(),
  };
  const memberKey = (vaultId, deviceId) => `${vaultId}\u0000${deviceId}`;

  function exec(rawSql, params) {
    const sql = rawSql.replace(/\s+/g, ' ').trim();
    const noRows = { rows: [], changes: 0 };

    if (sql.startsWith('SELECT window_start, count FROM sync_rate_limits WHERE key = ?')) {
      const row = tables.sync_rate_limits.get(params[0]);
      return { rows: row ? [{ ...row }] : [], changes: 0 };
    }
    if (sql.startsWith('INSERT INTO sync_rate_limits (key, window_start, count) VALUES (?, ?, 1)')) {
      tables.sync_rate_limits.set(params[0], {
        key: params[0],
        window_start: params[1],
        count: 1,
      });
      return { rows: [], changes: 1 };
    }
    if (sql === 'UPDATE sync_rate_limits SET count = count + 1 WHERE key = ?') {
      const row = tables.sync_rate_limits.get(params[0]);
      if (!row) return noRows;
      row.count += 1;
      return { rows: [], changes: 1 };
    }

    if (sql.startsWith('INSERT INTO sync_devices')) {
      const [deviceId, name, identityPublicKey, exchangePublicKey, tokenHash, createdAt, lastSeenAt] = params;
      const existing = tables.sync_devices.get(deviceId);
      tables.sync_devices.set(deviceId, {
        device_id: deviceId,
        name,
        identity_public_key: identityPublicKey,
        exchange_public_key: exchangePublicKey,
        token_hash: tokenHash,
        created_at: existing ? existing.created_at : createdAt,
        last_seen_at: lastSeenAt,
        revoked_at: null,
      });
      return { rows: [], changes: 1 };
    }
    if (sql === 'SELECT * FROM sync_devices WHERE token_hash = ? AND revoked_at IS NULL') {
      const rows = [...tables.sync_devices.values()].filter(
        (row) => row.token_hash === params[0] && row.revoked_at == null
      );
      return { rows: rows.map((row) => ({ ...row })), changes: 0 };
    }
    if (sql === 'UPDATE sync_devices SET last_seen_at = ? WHERE device_id = ?') {
      const row = tables.sync_devices.get(params[1]);
      if (!row) return noRows;
      row.last_seen_at = params[0];
      return { rows: [], changes: 1 };
    }
    if (sql === 'UPDATE sync_devices SET revoked_at = ? WHERE device_id = ? AND revoked_at IS NULL') {
      const row = tables.sync_devices.get(params[1]);
      if (!row || row.revoked_at != null) return noRows;
      row.revoked_at = params[0];
      return { rows: [], changes: 1 };
    }

    if (sql.startsWith('SELECT 1 AS ok FROM sync_vault_members WHERE vault_id = ? AND device_id = ?')) {
      const row = tables.sync_vault_members.get(memberKey(params[0], params[1]));
      return { rows: row ? [{ ok: 1 }] : [], changes: 0 };
    }
    if (sql.startsWith('INSERT INTO sync_vault_members (vault_id, device_id, role, created_at) VALUES (?, ?, ?, ?)')) {
      const key = memberKey(params[0], params[1]);
      if (tables.sync_vault_members.has(key)) return noRows;
      tables.sync_vault_members.set(key, {
        vault_id: params[0],
        device_id: params[1],
        role: params[2],
        created_at: params[3],
      });
      return { rows: [], changes: 1 };
    }

    if (sql.startsWith('SELECT version FROM sync_vaults WHERE vault_id = ?')) {
      const row = tables.sync_vaults.get(params[0]);
      return { rows: row ? [{ version: row.version }] : [], changes: 0 };
    }
    if (sql === 'SELECT * FROM sync_vaults WHERE vault_id = ?') {
      const row = tables.sync_vaults.get(params[0]);
      return { rows: row ? [{ ...row }] : [], changes: 0 };
    }
    if (sql.startsWith('INSERT INTO sync_vaults')) {
      const [vaultId, nonce, ciphertext, mac, signature, updatedBy, updatedAt] = params;
      if (tables.sync_vaults.has(vaultId)) {
        throw new Error('UNIQUE constraint failed: sync_vaults.vault_id');
      }
      tables.sync_vaults.set(vaultId, {
        vault_id: vaultId,
        version: 1,
        nonce,
        ciphertext,
        mac,
        signature,
        updated_by: updatedBy,
        updated_at: updatedAt,
      });
      return { rows: [], changes: 1 };
    }
    if (sql.startsWith('UPDATE sync_vaults SET version = ?')) {
      const [version, nonce, ciphertext, mac, signature, updatedBy, updatedAt, vaultId, expectedVersion] = params;
      const row = tables.sync_vaults.get(vaultId);
      if (!row || row.version !== expectedVersion) return noRows;
      Object.assign(row, {
        version,
        nonce,
        ciphertext,
        mac,
        signature,
        updated_by: updatedBy,
        updated_at: updatedAt,
      });
      return { rows: [], changes: 1 };
    }

    if (sql.startsWith('DELETE FROM sync_links WHERE owner_device_id = ?')) {
      let changes = 0;
      for (const [linkId, row] of tables.sync_links) {
        if (row.owner_device_id === params[0] && (row.status === 'waiting' || row.status === 'joined')) {
          tables.sync_links.delete(linkId);
          changes += 1;
        }
      }
      return { rows: [], changes };
    }
    if (sql.startsWith('SELECT link_id FROM sync_links WHERE code_hash = ?')) {
      const rows = [...tables.sync_links.values()]
        .filter(
          (row) =>
            row.code_hash === params[0] &&
            (row.status === 'waiting' || row.status === 'joined') &&
            row.expires_at > params[1]
        )
        .map((row) => ({ link_id: row.link_id }));
      return { rows, changes: 0 };
    }
    if (sql.startsWith('INSERT INTO sync_links')) {
      const [linkId, codeHash, ownerDeviceId, ownerExchangePublicKey, ownerIdentityPublicKey, vaultId, expiresAt, createdAt] = params;
      tables.sync_links.set(linkId, {
        link_id: linkId,
        code_hash: codeHash,
        owner_device_id: ownerDeviceId,
        owner_exchange_public_key: ownerExchangePublicKey,
        owner_identity_public_key: ownerIdentityPublicKey,
        joiner_device_id: null,
        joiner_exchange_public_key: null,
        joiner_identity_public_key: null,
        vault_id: vaultId,
        expires_at: expiresAt,
        status: 'waiting',
        encrypted_vault_key: null,
        nonce: null,
        mac: null,
        signature: null,
        created_at: createdAt,
        completed_at: null,
      });
      return { rows: [], changes: 1 };
    }
    if (sql.startsWith('SELECT * FROM sync_links WHERE code_hash = ?')) {
      const rows = [...tables.sync_links.values()].filter(
        (row) => row.code_hash === params[0] && row.status === 'waiting' && row.expires_at > params[1]
      );
      return { rows: rows.map((row) => ({ ...row })), changes: 0 };
    }
    if (sql.startsWith('SELECT * FROM sync_links WHERE link_id = ? AND owner_device_id = ?')) {
      const row = tables.sync_links.get(params[0]);
      return { rows: row && row.owner_device_id === params[1] ? [{ ...row }] : [], changes: 0 };
    }
    if (sql.startsWith('SELECT * FROM sync_links WHERE link_id = ?')) {
      const row = tables.sync_links.get(params[0]);
      return { rows: row ? [{ ...row }] : [], changes: 0 };
    }
    if (sql.startsWith('UPDATE sync_links SET joiner_device_id = ?')) {
      const [joinerDeviceId, joinerExchangeKey, joinerIdentityKey, linkId] = params;
      const row = tables.sync_links.get(linkId);
      if (!row || row.status !== 'waiting') return noRows;
      Object.assign(row, {
        joiner_device_id: joinerDeviceId,
        joiner_exchange_public_key: joinerExchangeKey,
        joiner_identity_public_key: joinerIdentityKey,
        status: 'joined',
      });
      return { rows: [], changes: 1 };
    }
    if (sql.startsWith('UPDATE sync_links SET encrypted_vault_key = ?')) {
      const [encryptedVaultKey, nonce, mac, signature, completedAt, linkId] = params;
      const row = tables.sync_links.get(linkId);
      if (!row || row.status !== 'joined') return noRows;
      Object.assign(row, {
        encrypted_vault_key: encryptedVaultKey,
        nonce,
        mac,
        signature,
        status: 'complete',
        completed_at: completedAt,
      });
      return { rows: [], changes: 1 };
    }

    if (sql.startsWith('INSERT INTO sync_recovery')) {
      const [recoveryId, vaultId, nonce, ciphertext, mac, updatedAt] = params;
      tables.sync_recovery.set(recoveryId, {
        recovery_id: recoveryId,
        vault_id: vaultId,
        nonce,
        ciphertext,
        mac,
        updated_at: updatedAt,
      });
      return { rows: [], changes: 1 };
    }
    if (sql === 'SELECT * FROM sync_recovery WHERE recovery_id = ?') {
      const row = tables.sync_recovery.get(params[0]);
      return { rows: row ? [{ ...row }] : [], changes: 0 };
    }

    throw new Error(`FakeD1 chưa hỗ trợ câu lệnh: ${sql}`);
  }

  const snapshot = () =>
    JSON.stringify(
      Object.fromEntries(Object.entries(tables).map(([name, table]) => [name, [...table.entries()]]))
    );
  const restore = (saved) => {
    const parsed = JSON.parse(saved);
    for (const [name, entries] of Object.entries(parsed)) {
      tables[name].clear();
      for (const [key, value] of entries) tables[name].set(key, value);
    }
  };

  class FakeStatement {
    constructor(sql, params = []) {
      this.sql = sql;
      this.params = params;
    }

    bind(...params) {
      return new FakeStatement(this.sql, params);
    }

    async first(column) {
      const { rows } = exec(this.sql, this.params);
      const row = rows[0] ?? null;
      if (row != null && column) return row[column];
      return row;
    }

    async run() {
      const { changes } = exec(this.sql, this.params);
      return { success: true, meta: { changes } };
    }

    async all() {
      const { rows } = exec(this.sql, this.params);
      return { success: true, results: rows, meta: {} };
    }
  }

  const db = {
    tables,
    prepare(sql) {
      return new FakeStatement(sql);
    },
    async batch(statements) {
      const saved = snapshot();
      try {
        const results = [];
        for (const statement of statements) results.push(await statement.run());
        return results;
      } catch (error) {
        restore(saved);
        throw error;
      }
    },
    member(vaultId, deviceId) {
      return tables.sync_vault_members.get(memberKey(vaultId, deviceId)) ?? null;
    },
  };

  return db;
}

async function call(env, path, { method = 'POST', token, body } = {}) {
  const headers = { 'content-type': 'application/json' };
  if (token) headers.authorization = `Bearer ${token}`;
  const request = new Request(`${BASE_URL}${path}`, {
    method,
    headers,
    body: method === 'GET' ? undefined : JSON.stringify(body ?? {}),
  });
  const response = await worker.fetch(request, env);
  const payload = await response.json();
  return { status: response.status, payload };
}

async function registerDevice(env, label) {
  const deviceId = `${label}-device`.padEnd(32, '0');
  const { status, payload } = await call(env, '/sync/register', {
    body: {
      deviceId,
      name: `Thiết bị ${label}`,
      identityPublicKey: bytes(32, label.charCodeAt(0)),
      exchangePublicKey: bytes(32, label.charCodeAt(0) + 1),
    },
  });
  assert.equal(status, 200);
  assert.equal(typeof payload.token, 'string');
  return { deviceId, token: payload.token };
}

async function pushVault(env, device, vaultId, baseVersion = 0) {
  return call(env, '/sync/push', {
    token: device.token,
    body: {
      vaultId,
      baseVersion,
      nonce: NONCE,
      ciphertext: bytes(64, 9),
      mac: MAC,
      signature: SIGNATURE,
    },
  });
}

async function pullVault(env, device, vaultId) {
  return call(env, '/sync/pull', {
    token: device.token,
    body: { vaultId },
  });
}

async function createLink(env, device, vaultId) {
  return call(env, '/sync/device/link', {
    token: device.token,
    body: {
      action: 'create',
      vaultId,
      exchangePublicKey: bytes(32, 11),
      identityPublicKey: bytes(32, 12),
    },
  });
}

async function joinLink(env, device, code) {
  return call(env, '/sync/device/link', {
    token: device.token,
    body: {
      action: 'join',
      code,
      exchangePublicKey: bytes(32, 13),
      identityPublicKey: bytes(32, 14),
    },
  });
}

async function completeLink(env, device, linkId) {
  return call(env, '/sync/device/link', {
    token: device.token,
    body: {
      action: 'complete',
      linkId,
      encryptedVaultKey: WRAPPED_KEY,
      nonce: NONCE,
      mac: MAC,
      signature: SIGNATURE,
    },
  });
}

async function storeRecovery(env, device, vaultId, recoveryId = RECOVERY_ID) {
  return call(env, '/sync/recovery', {
    token: device.token,
    body: {
      action: 'store',
      recoveryId,
      vaultId,
      nonce: NONCE,
      ciphertext: WRAPPED_KEY,
      mac: MAC,
    },
  });
}

async function fetchRecovery(env, device, recoveryId = RECOVERY_ID) {
  return call(env, '/sync/recovery', {
    token: device.token,
    body: { action: 'fetch', recoveryId },
  });
}

test('đẩy lần đầu tạo vault và thành viên owner', async () => {
  const env = { DB: createFakeD1() };
  const a = await registerDevice(env, 'a');

  const first = await pushVault(env, a, VAULT_ID, 0);
  assert.equal(first.status, 200);
  assert.equal(first.payload.version, 1);
  assert.equal(env.DB.member(VAULT_ID, a.deviceId)?.role, 'owner');

  const second = await pushVault(env, a, VAULT_ID, 1);
  assert.equal(second.status, 200);
  assert.equal(second.payload.version, 2);

  const stale = await pushVault(env, a, VAULT_ID, 1);
  assert.equal(stale.status, 409);
  assert.equal(stale.payload.error.code, 'conflict');
  assert.equal(stale.payload.error.currentVersion, 2);
});

test('thiết bị không phải thành viên bị từ chối khi vault đã tồn tại', async () => {
  const env = { DB: createFakeD1() };
  const a = await registerDevice(env, 'a');
  const b = await registerDevice(env, 'b');
  await pushVault(env, a, VAULT_ID, 0);

  const pull = await pullVault(env, b, VAULT_ID);
  assert.equal(pull.status, 403);
  assert.equal(pull.payload.error.code, 'forbidden');

  const push = await pushVault(env, b, VAULT_ID, 1);
  assert.equal(push.status, 403);

  const link = await createLink(env, b, VAULT_ID);
  assert.equal(link.status, 403);

  const missing = await pullVault(env, b, OTHER_VAULT_ID);
  assert.equal(missing.status, 200);
  assert.equal(missing.payload.exists, false);
});

test('liên kết chỉ thêm thành viên mới sau khi hoàn tất', async () => {
  const env = { DB: createFakeD1() };
  const a = await registerDevice(env, 'a');
  const b = await registerDevice(env, 'b');
  await pushVault(env, a, VAULT_ID, 0);

  const created = await createLink(env, a, VAULT_ID);
  assert.equal(created.status, 200);
  assert.match(created.payload.code, /^\d{6}$/);

  const early = await completeLink(env, a, created.payload.linkId);
  assert.equal(early.status, 400);
  assert.equal(early.payload.error.code, 'link_not_ready');

  const joined = await joinLink(env, b, created.payload.code);
  assert.equal(joined.status, 200);
  assert.equal(env.DB.member(VAULT_ID, b.deviceId), null);

  const beforeComplete = await pullVault(env, b, VAULT_ID);
  assert.equal(beforeComplete.status, 403);

  const completed = await completeLink(env, a, created.payload.linkId);
  assert.equal(completed.status, 200);

  assert.equal(env.DB.member(VAULT_ID, b.deviceId)?.role, 'linked');
  const afterComplete = await pullVault(env, b, VAULT_ID);
  assert.equal(afterComplete.status, 200);
  assert.equal(afterComplete.payload.exists, true);
  assert.equal(afterComplete.payload.version, 1);

  const pushed = await pushVault(env, b, VAULT_ID, 1);
  assert.equal(pushed.status, 200);
  assert.equal(pushed.payload.version, 2);
});

test('chỉ thiết bị tạo liên kết và còn là thành viên mới hoàn tất được', async () => {
  const env = { DB: createFakeD1() };
  const a = await registerDevice(env, 'a');
  const b = await registerDevice(env, 'b');
  const c = await registerDevice(env, 'c');
  await pushVault(env, a, VAULT_ID, 0);
  const created = await createLink(env, a, VAULT_ID);
  await joinLink(env, b, created.payload.code);

  const stranger = await completeLink(env, c, created.payload.linkId);
  assert.equal(stranger.status, 404);
  assert.equal(stranger.payload.error.code, 'link_not_found');

  env.DB.tables.sync_vault_members.delete(`${VAULT_ID}\u0000${a.deviceId}`);
  const removed = await completeLink(env, a, created.payload.linkId);
  assert.equal(removed.status, 403);
  assert.equal(removed.payload.error.code, 'forbidden');
  assert.equal(env.DB.member(VAULT_ID, b.deviceId), null);
});

test('mã liên kết cũ bị hủy khi tạo mã mới', async () => {
  const env = { DB: createFakeD1() };
  const a = await registerDevice(env, 'a');
  const b = await registerDevice(env, 'b');
  await pushVault(env, a, VAULT_ID, 0);
  const first = await createLink(env, a, VAULT_ID);
  const second = await createLink(env, a, VAULT_ID);
  assert.equal(second.status, 200);
  assert.notEqual(first.payload.linkId, second.payload.linkId);

  const stale = await joinLink(env, b, first.payload.code);
  if (first.payload.code === second.payload.code) {
    assert.equal(stale.status, 200);
  } else {
    assert.equal(stale.status, 404);
    assert.equal(stale.payload.error.code, 'link_not_found');
  }
});

test('khôi phục: lưu cần thành viên, fetch thêm thành viên recovery', async () => {
  const env = { DB: createFakeD1() };
  const a = await registerDevice(env, 'a');
  const b = await registerDevice(env, 'b');
  await pushVault(env, a, VAULT_ID, 0);

  const denied = await storeRecovery(env, b, VAULT_ID);
  assert.equal(denied.status, 403);

  const stored = await storeRecovery(env, a, VAULT_ID);
  assert.equal(stored.status, 200);

  const fetched = await fetchRecovery(env, b);
  assert.equal(fetched.status, 200);
  assert.equal(fetched.payload.vaultId, VAULT_ID);
  assert.equal(fetched.payload.ciphertext, WRAPPED_KEY);
  assert.equal(env.DB.member(VAULT_ID, b.deviceId)?.role, 'recovery');

  const pull = await pullVault(env, b, VAULT_ID);
  assert.equal(pull.status, 200);
  assert.equal(pull.payload.exists, true);

  const missing = await fetchRecovery(env, b, 'cd'.repeat(32));
  assert.equal(missing.status, 404);
  assert.equal(missing.payload.error.code, 'recovery_not_found');
});

test('thu hồi thiết bị chặn token nhưng giữ thành viên', async () => {
  const env = { DB: createFakeD1() };
  const a = await registerDevice(env, 'a');
  const b = await registerDevice(env, 'b');
  await pushVault(env, a, VAULT_ID, 0);
  const created = await createLink(env, a, VAULT_ID);
  await joinLink(env, b, created.payload.code);
  await completeLink(env, a, created.payload.linkId);

  const revoked = await call(env, '/sync/revoke', {
    token: b.token,
    body: { deviceId: b.deviceId },
  });
  assert.equal(revoked.status, 200);

  const afterRevoke = await pullVault(env, b, VAULT_ID);
  assert.equal(afterRevoke.status, 401);
  assert.equal(env.DB.member(VAULT_ID, b.deviceId)?.role, 'linked');

  const owner = await pullVault(env, a, VAULT_ID);
  assert.equal(owner.status, 200);

  const again = await registerDevice(env, 'b');
  const restored = await pullVault(env, again, VAULT_ID);
  assert.equal(restored.status, 200);
  assert.equal(restored.payload.exists, true);
});

test('sức khỏe dịch vụ và endpoint không tồn tại', async () => {
  const env = { DB: createFakeD1() };
  const health = await call(env, '/health', { method: 'GET' });
  assert.equal(health.status, 200);
  assert.equal(health.payload.ok, true);
  assert.equal(health.payload.apiVersion, 1);

  const missing = await call(env, '/sync/unknown', { method: 'GET' });
  assert.equal(missing.status, 404);
  assert.equal(missing.payload.error.code, 'not_found');
});
