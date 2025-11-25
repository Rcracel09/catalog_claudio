/**
 * Configuração centralizada de autenticação para todas as apps do catalog
 */

export interface AuthConfig {
  // URL do serviço de login (projeto_ltp_labs)
  loginUrl: string;
  // URL da API de autenticação
  authApiUrl: string;
  // Nome da chave no localStorage onde o token é armazenado
  tokenKey: string;
  // Nome da chave no localStorage onde os dados do user são armazenados
  userKey: string;
}

// Detectar ambiente e configurar URLs apropriadas
const getMinikubeIp = () => {
  // Em produção, use variáveis de ambiente
  // Em desenvolvimento local, use localhost
  return window.location.hostname === 'localhost' 
    ? 'localhost' 
    : window.location.hostname;
};

export const authConfig: AuthConfig = {
  // URL do login do projeto_ltp_labs
  loginUrl: `http://${getMinikubeIp()}:30300/login`,
  // URL da API de autenticação (através do ingress)
  authApiUrl: `http://${getMinikubeIp()}:30300/api/auth`,
  // Chaves do localStorage (compartilhadas entre todas as apps)
  tokenKey: 'auth_token',
  userKey: 'app_user'
};

// Permitir override via variáveis de ambiente (Vite)
if (import.meta.env.VITE_LOGIN_URL) {
  authConfig.loginUrl = import.meta.env.VITE_LOGIN_URL;
}
if (import.meta.env.VITE_AUTH_API_URL) {
  authConfig.authApiUrl = import.meta.env.VITE_AUTH_API_URL;
}
