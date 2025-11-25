/**
 * Biblioteca de autenticação compartilhada para apps do catalog
 * 
 * Uso:
 * 
 * 1. Envolver app com AuthGuard:
 *    import { AuthGuard } from '@shared/auth';
 *    
 *    <AuthGuard>
 *      <App />
 *    </AuthGuard>
 * 
 * 2. Usar hook useAuth para acessar dados do usuário:
 *    import { useAuth } from '@shared/auth';
 *    
 *    const { user, isAuthenticated, logout } = useAuth();
 * 
 * 3. Usar AuthService para operações imperativas:
 *    import { AuthService } from '@shared/auth';
 *    
 *    if (!AuthService.isAuthenticated()) {
 *      AuthService.redirectToLogin();
 *    }
 */

export { AuthGuard } from './AuthGuard';
export { AuthService } from './authService';
export { useAuth } from './useAuth';
export { authConfig } from './authConfig';
export type { User } from './authService';
export type { AuthConfig } from './authConfig';
export type { UseAuthReturn } from './useAuth';
