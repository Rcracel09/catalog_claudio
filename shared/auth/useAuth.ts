/**
 * React Hook para gerenciar autenticação
 */

import { useState, useEffect } from 'react';
import { AuthService } from './authService';
import type { User } from './authService';

export interface UseAuthReturn {
  user: User | null;
  token: string | null;
  isAuthenticated: boolean;
  isLoading: boolean;
  logout: () => void;
}

export function useAuth(): UseAuthReturn {
  const [user, setUser] = useState<User | null>(null);
  const [token, setToken] = useState<string | null>(null);
  const [isLoading, setIsLoading] = useState(true);

  useEffect(() => {
    // Carregar dados do localStorage
    const savedToken = AuthService.getToken();
    const savedUser = AuthService.getUser();

    setToken(savedToken);
    setUser(savedUser);
    setIsLoading(false);
  }, []);

  const logout = () => {
    AuthService.clearAuth();
    setUser(null);
    setToken(null);
    AuthService.redirectToLogin();
  };

  return {
    user,
    token,
    isAuthenticated: !!token && !!user,
    isLoading,
    logout
  };
}
