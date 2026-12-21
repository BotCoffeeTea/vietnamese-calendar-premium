export function isNonEmptyString(value, maxLength = 256) {
  return typeof value === 'string' && value.trim().length > 0 && value.length <= maxLength;
}

export function isValidId(value) {
  return typeof value === 'string' && /^[A-Za-z0-9_-]{8,96}$/.test(value);
}

export function isValidHex(value, length) {
  if (typeof value !== 'string') return false;
  if (length && value.length !== length) return false;
  return /^[0-9a-f]+$/i.test(value);
}

export function isBase64Like(value, maxLength = 2000000) {
  if (typeof value !== 'string' || value.length === 0 || value.length > maxLength) {
    return false;
  }
  return /^[A-Za-z0-9+/]+={0,2}$/.test(value);
}

export function normalizeLinkCode(value) {
  return String(value ?? '').replace(/\D/g, '').slice(0, 6);
}

export function isValidLinkCode(value) {
  return typeof value === 'string' && /^\d{6}$/.test(value);
}

export function isNonNegativeInteger(value) {
  return Number.isInteger(value) && value >= 0;
}
