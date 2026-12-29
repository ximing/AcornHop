import { observer, useService } from '@rabjs/react';
import { RefreshCw, Trash2 } from 'lucide-react';
import { DeviceService } from '../../../services/device.service';
import { ToastService } from '../../../components/toast/toast.service';
import DeviceIcon from '../../../components/device-icon';
import { transferTime } from '../../home/transfer-view';

function DeviceSettings() {
  const devices = useService(DeviceService);
  const toast = useService(ToastService);
  const remove = async (id: string, name: string) => {
    if (!(await toast.confirm('确定从账号中移除设备“' + name + '”？', '移除'))) return;
    try {
      await devices.removeDevice(id);
      toast.show('已移除设备', 'success');
    } catch {
      toast.show('移除设备失败，请重试', 'error');
    }
  };

  return (
    <section className="device-list">
      <header>
        <h2>已注册设备</h2>
        <button
          type="button"
          className="work-button"
          onClick={() => void devices.loadDevices()}
          disabled={devices.loading}
        >
          <RefreshCw size={15} className={devices.loading ? 'animate-spin' : ''} />
          刷新
        </button>
      </header>
      {devices.devices.length === 0 && (
        <p className="work-empty">{devices.loading ? '正在加载…' : '暂无已注册设备'}</p>
      )}
      {devices.devices
        .slice()
        .sort(
          (a, b) =>
            Number(devices.isCurrentDevice(b.id)) - Number(devices.isCurrentDevice(a.id)) ||
            b.isOnline - a.isOnline ||
            b.lastSeenAt - a.lastSeenAt
        )
        .map((device) => {
          const current = devices.isCurrentDevice(device.id);
          return (
            <div className="device-line" key={device.id}>
              <span>
                <DeviceIcon size={20} type={device.type} />
              </span>
              <div>
                <strong>{device.name}</strong>
                <small>
                  {current ? '当前设备 · ' : ''}
                  {device.lastSeenAt
                    ? '最近活跃 ' + transferTime(device.lastSeenAt)
                    : '尚无活跃记录'}
                </small>
              </div>
              <span className={device.isOnline ? 'online' : 'offline'}>
                {device.isOnline ? '在线' : '离线'}
              </span>
              {!current && (
                <button
                  type="button"
                  className="work-icon"
                  title="移除设备"
                  aria-label={'移除设备 ' + device.name}
                  onClick={() => void remove(device.id, device.name)}
                >
                  <Trash2 size={16} />
                </button>
              )}
            </div>
          );
        })}
    </section>
  );
}

export default observer(DeviceSettings);
