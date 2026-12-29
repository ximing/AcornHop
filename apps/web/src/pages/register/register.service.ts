import { Service } from '@rabjs/react';
import { AuthService } from '../../services/auth.service';
import { getApiBaseUrl } from '../../lib/env';

export class RegisterService extends Service {
  email = '';
  password = '';
  confirmPassword = '';
  isLoading = false;
  error: string | null = null;
  oidcEnabled = false;

  get authService() {
    return this.resolve(AuthService);
  }

  private isValidEmail(email: string): boolean {
    const emailRegex = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
    return emailRegex.test(email);
  }

  async loadOidc(): Promise<void> {
    try {
      const status = await this.authService.getOidcStatus();
      this.oidcEnabled = status.enabled;
    } catch {
      this.oidcEnabled = false;
    }
  }

  startOidc(): void {
    const baseUrl = getApiBaseUrl();
    window.location.assign(`${baseUrl}/api/auth/oidc/start?return=${encodeURIComponent('/')}`);
  }

  async register(): Promise<boolean> {
    if (!this.email || !this.password || !this.confirmPassword) {
      this.error = '请填写完整信息';
      return false;
    }

    if (!this.isValidEmail(this.email)) {
      this.error = '请输入有效的邮箱地址';
      return false;
    }

    if (this.password !== this.confirmPassword) {
      this.error = '两次输入的密码不一致';
      return false;
    }

    if (this.password.length < 6) {
      this.error = '密码至少需要 6 个字符';
      return false;
    }

    this.isLoading = true;
    this.error = null;

    try {
      await this.authService.register({
        email: this.email,
        password: this.password,
      });
      return true;
    } catch (e) {
      this.error = e instanceof Error ? e.message : '注册失败，请重试';
      return false;
    } finally {
      this.isLoading = false;
    }
  }
}
