export function loadFailureKey(error) {
  return error?.name === 'QuotaExceededError' || error?.name === 'SecurityError' ? 'storageUnavailable' : 'loadError';
}
