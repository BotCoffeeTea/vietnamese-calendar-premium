CREATE TABLE IF NOT EXISTS sync_devices (
  device_id TEXT PRIMARY KEY,
  name TEXT NOT NULL,
  identity_public_key TEXT NOT NULL,
  exchange_public_key TEXT NOT NULL,
  token_hash TEXT NOT NULL UNIQUE,
  created_at INTEGER NOT NULL,
  last_seen_at INTEGER,
  revoked_at INTEGER
);

CREATE TABLE IF NOT EXISTS sync_vaults (
  vault_id TEXT PRIMARY KEY,
  version INTEGER NOT NULL,
  nonce TEXT NOT NULL,
  ciphertext TEXT NOT NULL,
  mac TEXT NOT NULL,
  signature TEXT,
  updated_by TEXT NOT NULL,
  updated_at INTEGER NOT NULL
);

CREATE TABLE IF NOT EXISTS sync_vault_members (
  vault_id TEXT NOT NULL,
  device_id TEXT NOT NULL,
  role TEXT NOT NULL,
  created_at INTEGER NOT NULL,
  PRIMARY KEY (vault_id, device_id)
);

CREATE TABLE IF NOT EXISTS sync_links (
  link_id TEXT PRIMARY KEY,
  code_hash TEXT NOT NULL,
  owner_device_id TEXT NOT NULL,
  owner_exchange_public_key TEXT NOT NULL,
  owner_identity_public_key TEXT NOT NULL,
  joiner_device_id TEXT,
  joiner_exchange_public_key TEXT,
  joiner_identity_public_key TEXT,
  vault_id TEXT NOT NULL,
  expires_at INTEGER NOT NULL,
  status TEXT NOT NULL DEFAULT 'waiting',
  encrypted_vault_key TEXT,
  nonce TEXT,
  mac TEXT,
  signature TEXT,
  created_at INTEGER NOT NULL,
  completed_at INTEGER
);

CREATE TABLE IF NOT EXISTS sync_recovery (
  recovery_id TEXT PRIMARY KEY,
  vault_id TEXT NOT NULL,
  nonce TEXT NOT NULL,
  ciphertext TEXT NOT NULL,
  mac TEXT NOT NULL,
  updated_at INTEGER NOT NULL
);

CREATE TABLE IF NOT EXISTS sync_rate_limits (
  key TEXT PRIMARY KEY,
  window_start INTEGER NOT NULL,
  count INTEGER NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_sync_links_code ON sync_links(code_hash, status);
CREATE INDEX IF NOT EXISTS idx_sync_links_owner ON sync_links(owner_device_id, status);
CREATE INDEX IF NOT EXISTS idx_sync_vault_members_device ON sync_vault_members(device_id);
CREATE INDEX IF NOT EXISTS idx_sync_devices_token ON sync_devices(token_hash);
