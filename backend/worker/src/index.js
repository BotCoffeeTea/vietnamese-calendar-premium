import {
  isBase64Like,
  isNonEmptyString,
  isNonNegativeInteger,
  isValidHex,
  isValidId,
  isValidLinkCode,
  normalizeLinkCode,
} from './validation.js';

const API_VERSION = 1;
const LINK_TTL_MS = 5 * 60 * 1000;
const RATE_WINDOW_MS = 60 * 1000;

const CORS_HEADERS = {
  'access-control-allow-origin': '*',
  'access-control-allow-methods': 'GET,POST,OPTIONS',
  'access-control-allow-headers': 'content-type,authorization',
  'access-control-max-age': '600',
};

export default {
  async fetch(request, env) {
    try {
      if (request.method === 'OPTIONS') {
        return new Response(null, { status: 204, headers: CORS_HEADERS });
      }
      const url = new URL(request.url);
      const path = url.pathname.replace(/\/+$/, '') || '/';
      let response;
      if (request.method === 'GET' && path === '/health') {
        response = json({ ok: true, apiVersion: API_VERSION, service: 'lichviet-sync', time: Date.now() });
      } else if (request.method === 'POST' && path === '/sync/register') {
        response = await handleRegister(request, env);
      } else if (request.method === 'POST' && path === '/sync/device/link') {
        response = await handleLink(request, env);
      } else if (request.method === 'POST' && path === '/sync/push') {
        response = await handlePush(request, env);
      } else if (request.method === 'POST' && path === '/sync/pull') {
        response = await handlePull(request, env);
      } else if (request.method === 'POST' && path === '/sync/recovery') {
        response = await handleRecovery(request, env);
      } else if (request.method === 'POST' && path === '/sync/revoke') {
        response = await handleRevoke(request, env);
      } else {
        response = fail('not_found', 'Endpoint không tồn tại.', 404);
      }
      response.headers.set('cache-control', 'no-store');
      response.headers.set('x-content-type-options', 'nosniff');
      return response;
    } catch (error) {
      return fail('server_error', 'Lỗi máy chủ. Vui lòng thử lại.', 500);
    }
  },
};

async function handleRegister(request, env) {
  const ip = request.headers.get('cf-connecting-ip') ?? 'local';
  if (!(await checkRateLimit(env, `register:${await sha256Hex(ip)}`, 20))) {
    return fail('rate_limited', 'Quá nhiều yêu cầu đăng ký. Thử lại sau.', 429);
  }
  const body = await readJson(request);
  const deviceId = body.deviceId;
  const name = body.name;
  const identityPublicKey = body.identityPublicKey;
  const exchangePublicKey = body.exchangePublicKey;
  if (!isValidId(deviceId)) return fail('invalid_device_id', 'deviceId không hợp lệ.');
  if (!isNonEmptyString(name, 80)) return fail('invalid_name', 'Tên thiết bị không hợp lệ.');
  if (!isBase64Like(identityPublicKey, 256)) return fail('invalid_identity_key', 'identityPublicKey không hợp lệ.');
  if (!isBase64Like(exchangePublicKey, 256)) return fail('invalid_exchange_key', 'exchangePublicKey không hợp lệ.');

  const token = randomHex(32);
  const tokenHash = await sha256Hex(token);
  const now = Date.now();
  await env.DB.prepare(
    `INSERT INTO sync_devices
      (device_id, name, identity_public_key, exchange_public_key, token_hash, created_at, last_seen_at, revoked_at)
     VALUES (?, ?, ?, ?, ?, ?, ?, NULL)
     ON CONFLICT(device_id) DO UPDATE SET
       name = excluded.name,
       identity_public_key = excluded.identity_public_key,
       exchange_public_key = excluded.exchange_public_key,
       token_hash = excluded.token_hash,
       revoked_at = NULL,
       last_seen_at = excluded.last_seen_at`
  ).bind(deviceId, name.trim(), identityPublicKey, exchangePublicKey, tokenHash, now, now).run();

  return json({ ok: true, apiVersion: API_VERSION, token, deviceId });
}

async function handleLink(request, env) {
  const auth = await requireDevice(request, env);
  if (!auth.device) return auth.response;
  const device = auth.device;
  const body = await readJson(request);
  const action = body.action;

  if (!(await checkRateLimit(env, `link:${device.device_id}`, 120))) {
    return fail('rate_limited', 'Quá nhiều yêu cầu liên kết. Thử lại sau.', 429);
  }

  if (action === 'create') {
    const vaultId = body.vaultId;
    const exchangePublicKey = body.exchangePublicKey;
    const identityPublicKey = body.identityPublicKey;
    if (!isValidId(vaultId)) return fail('invalid_vault_id', 'vaultId không hợp lệ.');
    if (!isBase64Like(exchangePublicKey, 256)) return fail('invalid_exchange_key', 'exchangePublicKey không hợp lệ.');
    if (!isBase64Like(identityPublicKey, 256)) return fail('invalid_identity_key', 'identityPublicKey không hợp lệ.');
    if (!(await isVaultMember(env, vaultId, device.device_id))) {
      return fail(
        'forbidden',
        'Thiết bị không có quyền với vault này. Hãy đẩy dữ liệu lên máy chủ trước khi tạo mã liên kết.',
        403
      );
    }
    const now = Date.now();
    await env.DB.prepare(
      `DELETE FROM sync_links
       WHERE owner_device_id = ? AND status IN ('waiting', 'joined')`
    ).bind(device.device_id).run();

    let code = null;
    for (let attempt = 0; attempt < 5; attempt++) {
      const candidate = String(Math.floor(Math.random() * 1000000)).padStart(6, '0');
      const codeHash = await sha256Hex(candidate);
      const existing = await env.DB.prepare(
        `SELECT link_id FROM sync_links
         WHERE code_hash = ? AND status IN ('waiting', 'joined') AND expires_at > ?`
      ).bind(codeHash, now).first();
      if (!existing) {
        code = candidate;
        break;
      }
    }
    if (!code) return fail('link_code_exhausted', 'Không tạo được mã liên kết, thử lại.', 503);
    const linkId = randomHex(16);
    const codeHash = await sha256Hex(code);
    const expiresAt = now + LINK_TTL_MS;
    await env.DB.prepare(
      `INSERT INTO sync_links
        (link_id, code_hash, owner_device_id, owner_exchange_public_key,
         owner_identity_public_key, vault_id, expires_at, status, created_at)
       VALUES (?, ?, ?, ?, ?, ?, ?, 'waiting', ?)`
    ).bind(linkId, codeHash, device.device_id, exchangePublicKey, identityPublicKey, vaultId, expiresAt, now).run();
    return json({ ok: true, apiVersion: API_VERSION, code, linkId, expiresAt, vaultId });
  }

  if (action === 'join') {
    if (!(await checkRateLimit(env, `join:${device.device_id}`, 12))) {
      return fail('rate_limited', 'Quá nhiều lần thử mã. Thử lại sau.', 429);
    }
    const code = normalizeLinkCode(body.code);
    const exchangePublicKey = body.exchangePublicKey;
    const identityPublicKey = body.identityPublicKey;
    if (!isValidLinkCode(code)) return fail('invalid_code', 'Mã liên kết phải gồm 6 chữ số.');
    if (!isBase64Like(exchangePublicKey, 256)) return fail('invalid_exchange_key', 'exchangePublicKey không hợp lệ.');
    if (!isBase64Like(identityPublicKey, 256)) return fail('invalid_identity_key', 'identityPublicKey không hợp lệ.');
    const now = Date.now();
    const codeHash = await sha256Hex(code);
    const link = await env.DB.prepare(
      `SELECT * FROM sync_links
       WHERE code_hash = ? AND status = 'waiting' AND expires_at > ?`
    ).bind(codeHash, now).first();
    if (!link) return fail('link_not_found', 'Mã không hợp lệ hoặc đã hết hạn.', 404);
    if (link.owner_device_id === device.device_id) {
      return fail('self_link', 'Không thể dùng mã liên kết trên chính thiết bị đã tạo mã.', 400);
    }
    const updated = await env.DB.prepare(
      `UPDATE sync_links SET
         joiner_device_id = ?,
         joiner_exchange_public_key = ?,
         joiner_identity_public_key = ?,
         status = 'joined'
       WHERE link_id = ? AND status = 'waiting'`
    ).bind(device.device_id, exchangePublicKey, identityPublicKey, link.link_id).run();
    if ((updated.meta?.changes ?? 0) === 0) {
      return fail('link_already_joined', 'Mã liên kết đã được sử dụng.', 409);
    }
    return json({
      ok: true,
      apiVersion: API_VERSION,
      linkId: link.link_id,
      vaultId: link.vault_id,
      ownerExchangePublicKey: link.owner_exchange_public_key,
      ownerIdentityPublicKey: link.owner_identity_public_key,
      expiresAt: link.expires_at,
    });
  }

  if (action === 'status') {
    if (!isValidId(body.linkId)) return fail('invalid_link_id', 'linkId không hợp lệ.');
    const link = await env.DB.prepare('SELECT * FROM sync_links WHERE link_id = ?').bind(body.linkId).first();
    if (!link) return fail('link_not_found', 'Không tìm thấy liên kết.', 404);
    const isOwner = link.owner_device_id === device.device_id;
    const isJoiner = link.joiner_device_id === device.device_id;
    if (!isOwner && !isJoiner) return fail('forbidden', 'Bạn không thuộc liên kết này.', 403);
    const expired = link.expires_at < Date.now() && link.status !== 'complete';
    const status = expired ? 'expired' : link.status;
    if (isOwner) {
      return json({
        ok: true,
        apiVersion: API_VERSION,
        status,
        joinerExchangePublicKey: link.joiner_exchange_public_key,
        joinerIdentityPublicKey: link.joiner_identity_public_key,
        completedAt: link.completed_at,
      });
    }
    return json({
      ok: true,
      apiVersion: API_VERSION,
      status,
      ownerExchangePublicKey: link.owner_exchange_public_key,
      ownerIdentityPublicKey: link.owner_identity_public_key,
      encryptedVaultKey: link.encrypted_vault_key,
      nonce: link.nonce,
      mac: link.mac,
      signature: link.signature,
      completedAt: link.completed_at,
    });
  }

  if (action === 'complete') {
    if (!isValidId(body.linkId)) return fail('invalid_link_id', 'linkId không hợp lệ.');
    if (!isBase64Like(body.encryptedVaultKey, 256)) return fail('invalid_vault_key', 'encryptedVaultKey không hợp lệ.');
    if (!isBase64Like(body.nonce, 64)) return fail('invalid_nonce', 'nonce không hợp lệ.');
    if (!isBase64Like(body.mac, 64)) return fail('invalid_mac', 'mac không hợp lệ.');
    const signature = body.signature;
    if (!isBase64Like(signature, 256)) return fail('invalid_signature', 'signature không hợp lệ.');
    const now = Date.now();
    const link = await env.DB.prepare(
      `SELECT * FROM sync_links
       WHERE link_id = ? AND owner_device_id = ?`
    ).bind(body.linkId, device.device_id).first();
    if (!link) return fail('link_not_found', 'Không tìm thấy liên kết của thiết bị này.', 404);
    if (link.status !== 'joined') return fail('link_not_ready', 'Thiết bị mới chưa nhập mã liên kết.', 400);
    if (link.expires_at < now) return fail('link_expired', 'Mã liên kết đã hết hạn.', 400);
    if (!link.joiner_device_id) return fail('link_not_ready', 'Thiết bị mới chưa nhập mã liên kết.', 400);
    if (!(await isVaultMember(env, link.vault_id, device.device_id))) {
      return fail('forbidden', 'Thiết bị không có quyền với vault này.', 403);
    }
    // Cập nhật liên kết và thêm thiết bị mới vào vault trong cùng một batch
    // để thiết bị mới không thấy trạng thái 'complete' mà chưa có quyền truy cập.
    await env.DB.batch([
      env.DB.prepare(
        `UPDATE sync_links SET
           encrypted_vault_key = ?,
           nonce = ?,
           mac = ?,
           signature = ?,
           status = 'complete',
           completed_at = ?
         WHERE link_id = ? AND status = 'joined'`
      ).bind(body.encryptedVaultKey, body.nonce, body.mac, signature, now, link.link_id),
      memberStatement(env, link.vault_id, link.joiner_device_id, 'linked', now),
    ]);
    return json({ ok: true, apiVersion: API_VERSION, linkId: link.link_id });
  }

  return fail('invalid_action', 'action không hợp lệ.', 400);
}

async function handlePush(request, env) {
  const auth = await requireDevice(request, env);
  if (!auth.device) return auth.response;
  const device = auth.device;
  if (!(await checkRateLimit(env, `sync:${device.device_id}`, 120))) {
    return fail('rate_limited', 'Quá nhiều yêu cầu đồng bộ. Thử lại sau.', 429);
  }
  const body = await readJson(request);
  const vaultId = body.vaultId;
  const baseVersion = body.baseVersion;
  const nonce = body.nonce;
  const ciphertext = body.ciphertext;
  const mac = body.mac;
  const signature = body.signature;
  if (!isValidId(vaultId)) return fail('invalid_vault_id', 'vaultId không hợp lệ.');
  if (!isNonNegativeInteger(baseVersion)) return fail('invalid_version', 'baseVersion không hợp lệ.');
  if (!isBase64Like(nonce, 64)) return fail('invalid_nonce', 'nonce không hợp lệ.');
  if (!isBase64Like(ciphertext)) return fail('invalid_ciphertext', 'ciphertext không hợp lệ.');
  if (!isBase64Like(mac, 128)) return fail('invalid_mac', 'mac không hợp lệ.');
  if (!isBase64Like(signature, 256)) return fail('invalid_signature', 'signature không hợp lệ.');

  const now = Date.now();
  const existing = await env.DB.prepare('SELECT version FROM sync_vaults WHERE vault_id = ?').bind(vaultId).first();
  if (!existing) {
    if (baseVersion !== 0) {
      return conflict(0, 'Vault chưa tồn tại. Hãy tải lại trạng thái máy chủ.');
    }
    // Tạo vault và ghi thiết bị này là thành viên 'owner' trong cùng một batch;
    // nếu một câu lệnh lỗi thì không có vault nào bị bỏ lại mà không có thành viên.
    await env.DB.batch([
      env.DB.prepare(
        `INSERT INTO sync_vaults
          (vault_id, version, nonce, ciphertext, mac, signature, updated_by, updated_at)
         VALUES (?, 1, ?, ?, ?, ?, ?, ?)`
      ).bind(vaultId, nonce, ciphertext, mac, signature, device.device_id, now),
      memberStatement(env, vaultId, device.device_id, 'owner', now),
    ]);
    return json({ ok: true, apiVersion: API_VERSION, version: 1 });
  }

  if (!(await isVaultMember(env, vaultId, device.device_id))) {
    return fail('forbidden', 'Thiết bị không có quyền với vault này.', 403);
  }

  const currentVersion = existing.version;
  if (baseVersion !== currentVersion) {
    return conflict(currentVersion, 'Vault trên máy chủ đã thay đổi.');
  }
  const nextVersion = currentVersion + 1;
  const updated = await env.DB.prepare(
    `UPDATE sync_vaults SET
       version = ?,
       nonce = ?,
       ciphertext = ?,
       mac = ?,
       signature = ?,
       updated_by = ?,
       updated_at = ?
     WHERE vault_id = ? AND version = ?`
  ).bind(nextVersion, nonce, ciphertext, mac, signature, device.device_id, now, vaultId, currentVersion).run();
  if ((updated.meta?.changes ?? 0) === 0) {
    const latest = await env.DB.prepare('SELECT version FROM sync_vaults WHERE vault_id = ?').bind(vaultId).first();
    return conflict(latest?.version ?? currentVersion, 'Vault trên máy chủ đã thay đổi.');
  }
  return json({ ok: true, apiVersion: API_VERSION, version: nextVersion });
}

async function handlePull(request, env) {
  const auth = await requireDevice(request, env);
  if (!auth.device) return auth.response;
  const device = auth.device;
  if (!(await checkRateLimit(env, `sync:${device.device_id}`, 120))) {
    return fail('rate_limited', 'Quá nhiều yêu cầu đồng bộ. Thử lại sau.', 429);
  }
  const body = await readJson(request);
  const vaultId = body.vaultId;
  if (!isValidId(vaultId)) return fail('invalid_vault_id', 'vaultId không hợp lệ.');
  const vault = await env.DB.prepare('SELECT * FROM sync_vaults WHERE vault_id = ?').bind(vaultId).first();
  if (!vault) return json({ ok: true, apiVersion: API_VERSION, exists: false });
  if (!(await isVaultMember(env, vaultId, device.device_id))) {
    return fail('forbidden', 'Thiết bị không có quyền với vault này.', 403);
  }
  return json({
    ok: true,
    apiVersion: API_VERSION,
    exists: true,
    version: vault.version,
    nonce: vault.nonce,
    ciphertext: vault.ciphertext,
    mac: vault.mac,
    signature: vault.signature,
    updatedAt: vault.updated_at,
  });
}

async function handleRecovery(request, env) {
  const auth = await requireDevice(request, env);
  if (!auth.device) return auth.response;
  const device = auth.device;
  if (!(await checkRateLimit(env, `sync:${device.device_id}`, 120))) {
    return fail('rate_limited', 'Quá nhiều yêu cầu đồng bộ. Thử lại sau.', 429);
  }
  const body = await readJson(request);
  const action = body.action;
  const recoveryId = body.recoveryId;
  if (!isValidHex(recoveryId, 64)) return fail('invalid_recovery_id', 'recoveryId không hợp lệ.');

  if (action === 'store') {
    const vaultId = body.vaultId;
    if (!isValidId(vaultId)) return fail('invalid_vault_id', 'vaultId không hợp lệ.');
    if (!isBase64Like(body.nonce, 64)) return fail('invalid_nonce', 'nonce không hợp lệ.');
    if (!isBase64Like(body.ciphertext, 256)) return fail('invalid_ciphertext', 'ciphertext không hợp lệ.');
    if (!isBase64Like(body.mac, 64)) return fail('invalid_mac', 'mac không hợp lệ.');
    if (!(await isVaultMember(env, vaultId, device.device_id))) {
      return fail('forbidden', 'Thiết bị không có quyền với vault này.', 403);
    }
    await env.DB.prepare(
      `INSERT INTO sync_recovery (recovery_id, vault_id, nonce, ciphertext, mac, updated_at)
       VALUES (?, ?, ?, ?, ?, ?)
       ON CONFLICT(recovery_id) DO UPDATE SET
         vault_id = excluded.vault_id,
         nonce = excluded.nonce,
         ciphertext = excluded.ciphertext,
         mac = excluded.mac,
         updated_at = excluded.updated_at`
    ).bind(recoveryId, vaultId, body.nonce, body.ciphertext, body.mac, Date.now()).run();
    return json({ ok: true, apiVersion: API_VERSION });
  }

  if (action === 'fetch') {
    const recovery = await env.DB.prepare('SELECT * FROM sync_recovery WHERE recovery_id = ?').bind(recoveryId).first();
    if (!recovery) return fail('recovery_not_found', 'Không tìm thấy khóa khôi phục.', 404);
    await memberStatement(env, recovery.vault_id, device.device_id, 'recovery', Date.now()).run();
    return json({
      ok: true,
      apiVersion: API_VERSION,
      vaultId: recovery.vault_id,
      nonce: recovery.nonce,
      ciphertext: recovery.ciphertext,
      mac: recovery.mac,
    });
  }

  return fail('invalid_action', 'action không hợp lệ.', 400);
}

async function handleRevoke(request, env) {
  const auth = await requireDevice(request, env);
  if (!auth.device) return auth.response;
  const device = auth.device;
  const body = await readJson(request, true);
  if (body.deviceId && body.deviceId !== device.device_id) {
    return fail('forbidden', 'Chỉ có thể thu hồi thiết bị hiện tại.', 403);
  }
  await env.DB.prepare(
    'UPDATE sync_devices SET revoked_at = ? WHERE device_id = ? AND revoked_at IS NULL'
  ).bind(Date.now(), device.device_id).run();
  return json({ ok: true, apiVersion: API_VERSION });
}

async function isVaultMember(env, vaultId, deviceId) {
  const row = await env.DB.prepare(
    'SELECT 1 AS ok FROM sync_vault_members WHERE vault_id = ? AND device_id = ?'
  ).bind(vaultId, deviceId).first();
  return row != null;
}

function memberStatement(env, vaultId, deviceId, role, now) {
  return env.DB.prepare(
    `INSERT INTO sync_vault_members (vault_id, device_id, role, created_at)
     VALUES (?, ?, ?, ?)
     ON CONFLICT(vault_id, device_id) DO NOTHING`
  ).bind(vaultId, deviceId, role, now);
}

async function requireDevice(request, env) {
  const header = request.headers.get('authorization') ?? '';
  if (!header.startsWith('Bearer ')) {
    return { device: null, response: fail('unauthorized', 'Thiếu khóa xác thực thiết bị.', 401) };
  }
  const token = header.slice('Bearer '.length).trim();
  if (!token) {
    return { device: null, response: fail('unauthorized', 'Khóa xác thực thiết bị rỗng.', 401) };
  }
  const tokenHash = await sha256Hex(token);
  const device = await env.DB.prepare(
    'SELECT * FROM sync_devices WHERE token_hash = ? AND revoked_at IS NULL'
  ).bind(tokenHash).first();
  if (!device) {
    return { device: null, response: fail('unauthorized', 'Thiết bị chưa đăng ký hoặc đã bị thu hồi.', 401) };
  }
  await env.DB.prepare('UPDATE sync_devices SET last_seen_at = ? WHERE device_id = ?')
    .bind(Date.now(), device.device_id).run();
  return { device, response: null };
}

async function checkRateLimit(env, key, limit) {
  const now = Date.now();
  const row = await env.DB.prepare(
    'SELECT window_start, count FROM sync_rate_limits WHERE key = ?'
  ).bind(key).first();
  if (!row || now - row.window_start >= RATE_WINDOW_MS) {
    await env.DB.prepare(
      `INSERT INTO sync_rate_limits (key, window_start, count)
       VALUES (?, ?, 1)
       ON CONFLICT(key) DO UPDATE SET window_start = excluded.window_start, count = 1`
    ).bind(key, now).run();
    return true;
  }
  if (row.count >= limit) return false;
  await env.DB.prepare('UPDATE sync_rate_limits SET count = count + 1 WHERE key = ?')
    .bind(key).run();
  return true;
}

async function readJson(request, allowEmpty = false) {
  const length = Number(request.headers.get('content-length') ?? '0');
  if (length > 2 * 1024 * 1024) throw new Error('Payload quá lớn.');
  const text = await request.text();
  if (text.length > 2 * 1024 * 1024) throw new Error('Payload quá lớn.');
  if (!text.trim() && allowEmpty) return {};
  try {
    const parsed = JSON.parse(text);
    if (parsed && typeof parsed === 'object' && !Array.isArray(parsed)) return parsed;
  } catch (_) {
    // Trả lỗi bên dưới.
  }
  throw new Error('JSON không hợp lệ.');
}

async function sha256Hex(value) {
  const bytes = new TextEncoder().encode(value);
  const digest = await crypto.subtle.digest('SHA-256', bytes);
  return toHex(new Uint8Array(digest));
}

function randomHex(byteLength) {
  const bytes = new Uint8Array(byteLength);
  crypto.getRandomValues(bytes);
  return toHex(bytes);
}

function toHex(bytes) {
  return Array.from(bytes).map((byte) => byte.toString(16).padStart(2, '0')).join('');
}

function json(data, status = 200) {
  return new Response(JSON.stringify(data), {
    status,
    headers: { ...CORS_HEADERS, 'content-type': 'application/json; charset=utf-8' },
  });
}

function fail(code, message, status = 400) {
  return json({ ok: false, apiVersion: API_VERSION, error: { code, message } }, status);
}

function conflict(currentVersion, message) {
  return json({
    ok: false,
    apiVersion: API_VERSION,
    error: { code: 'conflict', message, currentVersion },
  }, 409);
}
