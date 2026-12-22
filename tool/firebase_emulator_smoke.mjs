const project = 'demo-lichviet';
const host = '127.0.0.1';
const firestoreBase =
  `http://${host}:8080/v1/projects/${project}/databases/(default)/documents`;
const authRestBase = `http://${host}:9099/identitytoolkit.googleapis.com/v1`;
const headers = {
  'content-type': 'application/json',
  authorization: 'Bearer owner',
};

function assert(condition, message) {
  if (!condition) {
    console.error(`FAIL: ${message}`);
    process.exit(1);
  }
}

async function main() {
  const email = 'emulator@example.com';
  const password = 'password123';
  const signUpResp = await fetch(
    `${authRestBase}/accounts:signUp?key=demo-api-key`,
    {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify({
        email,
        password,
        returnSecureToken: true,
      }),
    },
  );
  if (!signUpResp.ok) {
    assert(
      false,
      `Auth emulator không tạo được tài khoản: ${signUpResp.status} ${await signUpResp.text()}`,
    );
  }
  const signUpJson = await signUpResp.json();
  assert(
    typeof signUpJson.localId === 'string' &&
      signUpJson.localId.length > 0,
    'Auth emulator không trả localId (Firebase UID)',
  );
  const uid = signUpJson.localId;

  const signInResp = await fetch(
    `${authRestBase}/accounts:signInWithPassword?key=demo-api-key`,
    {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify({
        email,
        password,
        returnSecureToken: true,
      }),
    },
  );
  assert(signInResp.ok, `Auth emulator không đăng nhập lại được: ${signInResp.status}`);
  const signInJson = await signInResp.json();
  assert(signInJson.localId === uid, 'Firebase UID không ổn định giữa hai lần đăng nhập');
  const vaultId = 'vault-emulator-1';
  const recordId = 'event_00000000-0000-4000-8000-000000000001';
  const vaultPath = `users/${uid}/vaults/${vaultId}`;
  const recordsPath = `${vaultPath}/records`;
  const documentPath = `${recordsPath}/${recordId}`;

  const vaultFields = {
    schemaVersion: { integerValue: '1' },
    cryptoVersion: { stringValue: 'aes-256-gcm-v1' },
    createdAt: { integerValue: '1715472000000' },
    updatedAt: { integerValue: '1715472000000' },
    createdByDeviceId: { stringValue: 'device-emulator' },
  };
  const vaultMask = Object.keys(vaultFields)
    .map((field) => `updateMask.fieldPaths=${encodeURIComponent(field)}`)
    .join('&');
  const vaultResp = await fetch(
    `${firestoreBase}/${vaultPath}?${vaultMask}`,
    {
      method: 'PATCH',
      headers,
      body: JSON.stringify({ fields: vaultFields }),
    },
  );
  if (!vaultResp.ok) {
    assert(
      false,
      `Không tạo được vault: ${vaultResp.status} ${await vaultResp.text()}`,
    );
  }

  const recordFields = {
    uuid: { stringValue: '00000000-0000-5000-8000-000000000002' },
    schemaVersion: { integerValue: '1' },
    recordType: { stringValue: 'event' },
    revision: { integerValue: '1' },
    updatedAt: { integerValue: '1715472000000' },
    deviceId: { stringValue: 'device-emulator' },
    deletedAt: { nullValue: null },
    tombstone: { integerValue: '0' },
    cryptoVersion: { stringValue: 'aes-256-gcm-v1' },
    ciphertext: { stringValue: 'ZW5jcnlwdGVk' },
    nonce: { stringValue: 'bm9uY2U=' },
  };
  const recordMask = Object.keys(recordFields)
    .map((field) => `updateMask.fieldPaths=${encodeURIComponent(field)}`)
    .join('&');
  const recordResp = await fetch(
    `${firestoreBase}/${documentPath}?${recordMask}`,
    {
      method: 'PATCH',
      headers,
      body: JSON.stringify({ fields: recordFields }),
    },
  );
  if (!recordResp.ok) {
    assert(
      false,
      `Không ghi được record: ${recordResp.status} ${await recordResp.text()}`,
    );
  }

  const readResp = await fetch(`${firestoreBase}/${documentPath}`, { headers });
  assert(readResp.ok, `Không đọc được record: ${readResp.status}`);
  const readJson = await readResp.json();
  assert(readJson.fields?.revision?.integerValue === '1', 'Sai revision');
  assert(
    readJson.fields?.recordType?.stringValue === 'event',
    'Sai recordType',
  );
  assert(
    readJson.fields?.cryptoVersion?.stringValue === 'aes-256-gcm-v1',
    'Sai cryptoVersion',
  );
  assert(
    readJson.fields?.ciphertext?.stringValue === 'ZW5jcnlwdGVk',
    'Sai ciphertext',
  );
  assert(readJson.fields?.tombstone?.integerValue === '0', 'Sai tombstone');

  const listResp = await fetch(`${firestoreBase}/${recordsPath}`, { headers });
  assert(listResp.ok, `Không liệt kê được records: ${listResp.status}`);
  const listJson = await listResp.json();
  assert(
    Array.isArray(listJson.documents) &&
      listJson.documents.some((doc) => doc.name.endsWith(`/${recordId}`)),
    'Không thấy record trong danh sách',
  );

  const deleteResp = await fetch(`${firestoreBase}/${documentPath}`, {
    method: 'DELETE',
    headers,
  });
  assert(deleteResp.ok, `Không xóa được record: ${deleteResp.status}`);

  console.log('Firebase Emulator smoke test OK');
}

main().catch((error) => {
  console.error(error);
  process.exit(1);
});
