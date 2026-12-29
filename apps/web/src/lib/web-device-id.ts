// Both devices.id and transfer_sessions.source_device_id are VARCHAR(24).
// Use the same per-tab ID for registration and transfers, including reconnects.
export function webDeviceId(uuid: string) {
  return 'web-' + uuid.replaceAll('-', '').slice(-20);
}
