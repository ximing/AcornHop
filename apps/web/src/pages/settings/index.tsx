import { Link, useLocation } from 'react-router-dom';
import { Laptop, User, Keyboard, Monitor, Moon, Sun } from 'lucide-react';
import { getZenBridge } from '../../lib/zen-bridge';
import { useTheme } from '../../theme/theme-provider';
import AccountSettings from './components/account-settings';
import DeviceSettings from './components/device-settings';
import GeneralSettings from './components/general-settings';

const bridge = getZenBridge();
const desktop = bridge.isElectron || bridge.isDesktop;
const tabs = [
  { id: 'account', title: '账户', icon: User },
  { id: 'devices', title: '我的设备', icon: Laptop },
  { id: 'appearance', title: '外观', icon: Sun },
  ...(desktop ? [{ id: 'general', title: '快捷键', icon: Keyboard }] : []),
];

export default function SettingsPage() {
  const location = useLocation();
  const param = new URLSearchParams(location.search).get('tab');
  const active = tabs.find((tab) => tab.id === param)?.id || 'account';
  const theme = useTheme();
  return (
    <main className="secondary-page">
      <header className="page-title">
        <h1>设置</h1>
      </header>
      <nav className="settings-tabs" aria-label="设置分类">
        {tabs.map(({ id, title, icon: Icon }) => (
          <Link
            to={id === 'account' ? '/settings' : '/settings?tab=' + id}
            key={id}
            aria-current={active === id ? 'page' : undefined}
          >
            <Icon size={17} />
            {title}
          </Link>
        ))}
      </nav>
      <div className="settings-content">
        {active === 'account' && <AccountSettings />}
        {active === 'devices' && <DeviceSettings />}
        {active === 'general' && <GeneralSettings />}
        {active === 'appearance' && (
          <section className="appearance">
            <h2>主题模式</h2>
            <div>
              {(
                [
                  { mode: 'light', title: '浅色', icon: Sun },
                  { mode: 'dark', title: '深色', icon: Moon },
                  { mode: 'system', title: '跟随系统', icon: Monitor },
                ] as const
              ).map(({ mode, title, icon: Icon }) => (
                <button
                  key={mode}
                  type="button"
                  className="work-button"
                  aria-pressed={theme.mode === mode}
                  onClick={() => theme.setMode(mode)}
                >
                  <Icon size={17} />
                  {title}
                </button>
              ))}
            </div>
          </section>
        )}
      </div>
    </main>
  );
}
