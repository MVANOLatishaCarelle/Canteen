import {
  createContext,
  useContext,
  useEffect,
  useState,
  type ReactNode,
} from "react"
import { fetchCurrentUser, login as loginRequest } from "../api/auth"
import { clearToken, extractErrorMessage, getToken, onUnauthorized, setToken } from "../api/client"
import type { User } from "../api/types"

interface AuthContextValue {
  user: User | null
  status: "loading" | "authenticated" | "unauthenticated"
  login: (email: string, password: string) => Promise<User>
  logout: () => void
}

const AuthContext = createContext<AuthContextValue | null>(null)

export function AuthProvider({ children }: { children: ReactNode }) {
  const [user, setUser] = useState<User | null>(null)
  const [status, setStatus] = useState<AuthContextValue["status"]>("loading")

  const logout = () => {
    clearToken()
    setUser(null)
    setStatus("unauthenticated")
  }

  useEffect(() => {
    onUnauthorized(logout)
  }, [])

  useEffect(() => {
    // Pas de token stocké : inutile d'interroger l'API pour se l'entendre
    // confirmer par un 401 attendu à chaque premier chargement.
    if (!getToken()) {
      setStatus("unauthenticated")
      return
    }

    fetchCurrentUser()
      .then((currentUser) => {
        setUser(currentUser)
        setStatus("authenticated")
      })
      .catch(() => {
        clearToken()
        setStatus("unauthenticated")
      })
  }, [])

  const login = async (email: string, password: string): Promise<User> => {
    try {
      const { access_token, user: loggedInUser } = await loginRequest(email, password)
      setToken(access_token)
      setUser(loggedInUser)
      setStatus("authenticated")
      return loggedInUser
    } catch (error) {
      throw new Error(extractErrorMessage(error, "Connexion impossible."))
    }
  }

  return (
    <AuthContext.Provider value={{ user, status, login, logout }}>
      {children}
    </AuthContext.Provider>
  )
}

export function useAuth(): AuthContextValue {
  const context = useContext(AuthContext)

  if (!context) {
    throw new Error("useAuth doit être utilisé à l'intérieur de <AuthProvider>.")
  }

  return context
}
