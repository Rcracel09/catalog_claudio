/**
 * Serviço de autenticação para validar tokens e gerenciar sessão
 */

import { authConfig } from './authConfig';

export interface User {
  id: string;
  name: string;
  email: string;
  role: 'admin' | 'viewer';
}

// Cookie helpers
function setCookie(name: string, value: string, days: number = 7) {
  const expires = new Date();
  expires.setTime(expires.getTime() + days * 24 * 60 * 60 * 1000);
  // Use domain without port to share across all ports on same IP
  const domain = window.location.hostname;
  document.cookie = `${name}=${value};expires=${expires.toUTCString()};path=/;domain=${domain};SameSite=Lax`;
}

function getCookie(name: string): string | null {
  const nameEQ = name + "=";
  const ca = document.cookie.split(';');
  for (let i = 0; i < ca.length; i++) {
    let c = ca[i];
    while (c.charAt(0) === ' ') c = c.substring(1, c.length);
    if (c.indexOf(nameEQ) === 0) return c.substring(nameEQ.length, c.length);
  }
  return null;
}

function deleteCookie(name: string) {
  const domain = window.location.hostname;
  document.cookie = `${name}=;expires=Thu, 01 Jan 1970 00:00:00 UTC;path=/;domain=${domain}`;
}

export class AuthService {
  /**
   * Obter token (primeiro tenta cookie, depois localStorage para backward compatibility)
   */
  static getToken(): string | null {
    // Try cookie first
    const cookieToken = getCookie(authConfig.tokenKey);
    if (cookieToken) return cookieToken;
    
    // Fallback to localStorage
    return localStorage.getItem(authConfig.tokenKey);
  }

  /**
   * Salvar token (salva em cookie E localStorage)
   */
  static setToken(token: string): void {
    setCookie(authConfig.tokenKey, token, 7);
    localStorage.setItem(authConfig.tokenKey, token);
  }

  /**
   * Obter dados do usuário (primeiro tenta cookie, depois localStorage)
   */
  static getUser(): User | null {
    // Try cookie first
    const cookieUser = getCookie(authConfig.userKey);
    if (cookieUser) {
      try {
        return JSON.parse(decodeURIComponent(cookieUser)) as User;
      } catch (error) {
        console.error('Erro ao parsear dados do usuário do cookie:', error);
      }
    }
    
    // Fallback to localStorage
    const userJson = localStorage.getItem(authConfig.userKey);
    if (!userJson) return null;
    
    try {
      return JSON.parse(userJson) as User;
    } catch (error) {
      console.error('Erro ao parsear dados do usuário:', error);
      return null;
    }
  }

  /**
   * Salvar dados do usuário (salva em cookie E localStorage)
   */
  static setUser(user: User): void {
    const userJson = JSON.stringify(user);
    setCookie(authConfig.userKey, encodeURIComponent(userJson), 7);
    localStorage.setItem(authConfig.userKey, userJson);
  }

  /**
   * Verificar se o usuário está autenticado (tem token válido)
   */
  static isAuthenticated(): boolean {
    const token = this.getToken();
    return !!token;
  }

  /**
   * Validar token com o backend de autenticação
   */
  static async validateToken(token: string): Promise<boolean> {
    try {
      const response = await fetch(`${authConfig.authApiUrl}/validate`, {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
        },
        body: JSON.stringify({ token })
      });

      if (!response.ok) {
        return false;
      }

      const data = await response.json();
      return data.valid === true;
    } catch (error) {
      console.error('Erro ao validar token:', error);
      return false;
    }
  }

  /**
   * Limpar dados de autenticação
   */
  static clearAuth(): void {
    deleteCookie(authConfig.tokenKey);
    deleteCookie(authConfig.userKey);
    localStorage.removeItem(authConfig.tokenKey);
    localStorage.removeItem(authConfig.userKey);
  }

  /**
   * Redirecionar para a página de login
   * Salva a URL atual para retornar depois do login
   */
  static redirectToLogin(): void {
    // Salvar URL atual para redirect após login
    const currentUrl = window.location.href;
    sessionStorage.setItem('auth_redirect_url', currentUrl);
    
    // Redirecionar para o login do projeto_ltp_labs
    window.location.href = authConfig.loginUrl;
  }

  /**
   * Verificar autenticação e redirecionar se necessário
   * Retorna true se autenticado, false se redirecionou
   */
  static async checkAuthOrRedirect(): Promise<boolean> {
    const token = this.getToken();
    
    if (!token) {
      console.warn('Token não encontrado - redirecionando para login');
      this.redirectToLogin();
      return false;
    }

    // Validar token com backend (opcional - pode ser configurado)
    const isValid = await this.validateToken(token);
    
    if (!isValid) {
      console.warn('Token inválido ou expirado - redirecionando para login');
      this.clearAuth();
      this.redirectToLogin();
      return false;
    }

    return true;
  }

  /**
   * Processar redirect após login bem-sucedido
   * Deve ser chamado na página de callback
   */
  static handleAuthCallback(): string | null {
    const redirectUrl = sessionStorage.getItem('auth_redirect_url');
    if (redirectUrl) {
      sessionStorage.removeItem('auth_redirect_url');
      return redirectUrl;
    }
    return null;
  }
}
