import React, { useEffect, useRef } from 'react';
import { observer, useService, bindServices } from '@rabjs/react';
import { useLocation, useNavigate, Link } from 'react-router-dom';
import AuthLayout from '../../components/auth-layout';
import { LoginService } from './login.service';
import { sanitizeClientReturnTo } from '../../lib/oidc-error-text';

const LoginContent = observer(() => {
  const service = useService(LoginService);
  const navigate = useNavigate();
  const location = useLocation();
  const handledCodeRef = useRef<string | null>(null);

  useEffect(() => {
    void service.loadOidc();
  }, [service]);

  useEffect(() => {
    const params = new URLSearchParams(location.search);
    const oidcCode = params.get('oidc_code');
    const oidcError = params.get('oidc_error');
    const returnTo = sanitizeClientReturnTo(params.get('return'));

    if (oidcCode && handledCodeRef.current !== oidcCode) {
      handledCodeRef.current = oidcCode;
      navigate('/login', { replace: true });
      void service.completeOidcLogin(oidcCode).then((ok) => {
        if (ok) {
          navigate(returnTo, { replace: true });
        }
      });
      return;
    }

    if (oidcError) {
      service.noteOidcError(oidcError);
      navigate('/login', { replace: true });
    }
  }, [location.search, navigate, service]);

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    const success = await service.login();
    if (success) {
      navigate('/', { replace: true });
    }
  };

  return (
    <AuthLayout title="登录">
      {service.error && (
        <div className="p-3 rounded-xl bg-[var(--color-error)]/10 mb-4" role="alert">
          <p className="text-sm text-center text-[var(--color-error)]">{service.error}</p>
        </div>
      )}

      <form onSubmit={handleSubmit} className="space-y-1">
        <label
          htmlFor="email"
          className="mb-1.5 mt-4 block text-[13px] font-medium text-[var(--text-secondary)]"
        >
          邮箱
        </label>
        <input
          id="email"
          type="email"
          value={service.email}
          onChange={(e) => {
            service.email = e.target.value;
          }}
          placeholder="your@email.com"
          autoComplete="email"
          className="w-full h-12 px-4 bg-[var(--bg-surface)] border border-[var(--border-subtle)]
                       rounded-xl text-sm text-[var(--text-primary)] placeholder-[var(--text-muted)]
                       focus:outline-none focus:outline-2 focus:outline-offset-2 focus:outline-[var(--border-focus)]"
          required
        />

        <label
          htmlFor="password"
          className="mb-1.5 mt-4 block text-[13px] font-medium text-[var(--text-secondary)]"
        >
          密码
        </label>
        <input
          id="password"
          type="password"
          value={service.password}
          onChange={(e) => {
            service.password = e.target.value;
          }}
          placeholder="请输入密码"
          autoComplete="current-password"
          className="w-full h-12 px-4 bg-[var(--bg-surface)] border border-[var(--border-subtle)]
                       rounded-xl text-sm text-[var(--text-primary)] placeholder-[var(--text-muted)]
                       focus:outline-none focus:outline-2 focus:outline-offset-2 focus:outline-[var(--border-focus)]"
          required
        />

        <button
          type="submit"
          disabled={service.isLoading || service.isExchangingOidc}
          className="w-full h-12 bg-[var(--auth-primary)] text-[var(--on-auth-primary)]
                       rounded-xl font-semibold text-sm
                       enabled:hover:brightness-95 enabled:active:brightness-90 transition-[filter]
                       disabled:opacity-70 disabled:cursor-not-allowed mt-6"
        >
          {service.isLoading ? '登录中…' : '登录'}
        </button>
      </form>

      {(service.oidcEnabled || service.oidcError) && (
        <div className="mt-4 pt-4 border-t border-[var(--border-subtle)]">
          {service.oidcError && (
            <div className="p-3 rounded-xl bg-[var(--color-error)]/10 mb-3" role="alert">
              <p className="text-sm text-center text-[var(--color-error)]">{service.oidcError}</p>
            </div>
          )}
          {service.oidcEnabled && (
            <>
              <button
                type="button"
                disabled={service.isExchangingOidc}
                onClick={() => service.startOidc('/')}
                className="w-full h-12 bg-[var(--bg-surface)] border border-[var(--border-subtle)]
                             text-[var(--text-primary)] rounded-xl font-medium text-sm
                             hover:bg-[var(--auth-secondary)] transition-colors
                             disabled:opacity-70 disabled:cursor-not-allowed"
              >
                {service.isExchangingOidc ? '正在完成统一账号登录...' : '使用统一账号登录'}
              </button>
              <p className="text-xs text-center text-[var(--text-muted)] mt-2">
                使用已开通的统一账号登录，同邮箱账号将自动关联
              </p>
            </>
          )}
        </div>
      )}

      <p className="text-center text-sm text-[var(--text-secondary)] mt-6">
        还没有账号？{' '}
        <Link
          to="/register"
          className="font-medium text-[var(--accent)] underline-offset-4 hover:underline"
        >
          立即注册
        </Link>
      </p>
    </AuthLayout>
  );
});

export default bindServices(LoginContent, [LoginService]);
