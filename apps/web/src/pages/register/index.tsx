import React, { useEffect } from 'react';
import { observer, useService, bindServices } from '@rabjs/react';
import { useNavigate, Link } from 'react-router-dom';
import AuthLayout from '../../components/auth-layout';
import { RegisterService } from './register.service';

const RegisterContent = observer(() => {
  const service = useService(RegisterService);
  const navigate = useNavigate();

  useEffect(() => {
    void service.loadOidc();
  }, [service]);

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    const success = await service.register();
    if (success) {
      navigate('/', { replace: true });
    }
  };

  return (
    <AuthLayout title="创建账号">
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
          placeholder="至少 6 个字符"
          autoComplete="new-password"
          className="w-full h-12 px-4 bg-[var(--bg-surface)] border border-[var(--border-subtle)]
                       rounded-xl text-sm text-[var(--text-primary)] placeholder-[var(--text-muted)]
                       focus:outline-none focus:outline-2 focus:outline-offset-2 focus:outline-[var(--border-focus)]"
          required
        />

        <label
          htmlFor="confirm-password"
          className="mb-1.5 mt-4 block text-[13px] font-medium text-[var(--text-secondary)]"
        >
          确认密码
        </label>
        <input
          id="confirm-password"
          type="password"
          value={service.confirmPassword}
          onChange={(e) => {
            service.confirmPassword = e.target.value;
          }}
          placeholder="请再次输入密码"
          autoComplete="new-password"
          className="w-full h-12 px-4 bg-[var(--bg-surface)] border border-[var(--border-subtle)]
                       rounded-xl text-sm text-[var(--text-primary)] placeholder-[var(--text-muted)]
                       focus:outline-none focus:outline-2 focus:outline-offset-2 focus:outline-[var(--border-focus)]"
          required
        />

        <button
          type="submit"
          disabled={service.isLoading}
          className="w-full h-12 bg-[var(--auth-primary)] text-[var(--on-auth-primary)]
                       rounded-xl font-semibold text-sm
                       enabled:hover:brightness-95 enabled:active:brightness-90 transition-[filter]
                       disabled:opacity-70 disabled:cursor-not-allowed mt-6"
        >
          {service.isLoading ? '创建中…' : '创建账号'}
        </button>
      </form>

      {service.oidcEnabled && (
        <div className="mt-4 pt-4 border-t border-[var(--border-subtle)]">
          <button
            type="button"
            onClick={() => service.startOidc()}
            className="w-full h-12 bg-[var(--bg-surface)] border border-[var(--border-subtle)]
                         text-[var(--text-primary)] rounded-xl font-medium text-sm
                         hover:bg-[var(--auth-secondary)] transition-colors"
          >
            使用统一账号登录
          </button>
          <p className="text-xs text-center text-[var(--text-muted)] mt-2">
            已有统一账号可直接登录，新用户注册时将同步开通。
          </p>
        </div>
      )}

      <p className="text-center text-sm text-[var(--text-secondary)] mt-6">
        已有账号？{' '}
        <Link
          to="/login"
          className="font-medium text-[var(--accent)] underline-offset-4 hover:underline"
        >
          返回登录
        </Link>
      </p>
    </AuthLayout>
  );
});

export default bindServices(RegisterContent, [RegisterService]);
