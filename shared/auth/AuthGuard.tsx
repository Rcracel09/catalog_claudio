/**
 * Componente React que protege rotas e verifica autenticação
 * Redireciona automaticamente para login se não autenticado
 */

import { useEffect, useState } from 'react';
import type { ReactNode } from 'react';
import { AuthService } from './authService';

interface AuthGuardProps {
  children: ReactNode;
  fallback?: ReactNode;
  skipValidation?: boolean; // Se true, apenas verifica presença do token sem validar no backend
}

export function AuthGuard({ 
  children, 
  fallback = <AuthGuardLoading />,
  skipValidation = false 
}: AuthGuardProps) {
  const [isChecking, setIsChecking] = useState(true);
  const [isAuthenticated, setIsAuthenticated] = useState(false);

  useEffect(() => {
    const checkAuth = async () => {
      console.log('🔍 AuthGuard: Starting auth check');
      console.log('🔍 skipValidation:', skipValidation);
      
      // Check if we're coming back from login with token in URL
      const urlParams = new URLSearchParams(window.location.search);
      const tokenFromUrl = urlParams.get('token');
      const userFromUrl = urlParams.get('user');
      
      if (tokenFromUrl && userFromUrl) {
        console.log('✅ Found token in URL - saving to cookies and localStorage');
        try {
          const userData = JSON.parse(decodeURIComponent(userFromUrl));
          AuthService.setToken(tokenFromUrl);
          AuthService.setUser(userData);
          
          // Clean URL
          window.history.replaceState({}, document.title, window.location.pathname);
          
          console.log('✅ Token saved, reloading auth check');
        } catch (error) {
          console.error('❌ Error parsing user data from URL:', error);
        }
      }
      
      if (skipValidation) {
        // Apenas verificar se o token existe (mais rápido)
        const token = AuthService.getToken();
        const user = AuthService.getUser();
        
        console.log('🔍 Token exists:', !!token);
        console.log('🔍 User exists:', !!user);
        console.log('🔍 Token value:', token ? token.substring(0, 20) + '...' : 'null');
        console.log('🔍 User value:', user);
        
        const hasToken = AuthService.isAuthenticated();
        console.log('🔍 isAuthenticated():', hasToken);
        
        if (!hasToken) {
          console.warn('❌ No token found - redirecting to login');
          AuthService.redirectToLogin();
          return;
        }
        
        console.log('✅ Token found - allowing access');
        setIsAuthenticated(true);
        setIsChecking(false);
      } else {
        // Validar token com o backend
        console.log('🔍 Validating token with backend...');
        const authenticated = await AuthService.checkAuthOrRedirect();
        console.log('🔍 Backend validation result:', authenticated);
        
        if (authenticated) {
          setIsAuthenticated(true);
          setIsChecking(false);
        }
        // Se não autenticado, checkAuthOrRedirect já fez o redirect
      }
    };

    checkAuth();
  }, [skipValidation]);

  if (isChecking) {
    return <>{fallback}</>;
  }

  if (!isAuthenticated) {
    // Normalmente não chegamos aqui porque redirectToLogin é chamado
    return null;
  }

  return <>{children}</>;
}

// Componente de loading padrão
function AuthGuardLoading() {
  return (
    <div style={{
      display: 'flex',
      justifyContent: 'center',
      alignItems: 'center',
      minHeight: '100vh',
      fontFamily: 'system-ui, -apple-system, sans-serif'
    }}>
      <div style={{ textAlign: 'center' }}>
        <div style={{
          width: '50px',
          height: '50px',
          border: '4px solid #f3f3f3',
          borderTop: '4px solid #3498db',
          borderRadius: '50%',
          animation: 'spin 1s linear infinite',
          margin: '0 auto 20px'
        }} />
        <p style={{ color: '#666' }}>Verificando autenticação...</p>
        <style>{`
          @keyframes spin {
            0% { transform: rotate(0deg); }
            100% { transform: rotate(360deg); }
          }
        `}</style>
      </div>
    </div>
  );
}
