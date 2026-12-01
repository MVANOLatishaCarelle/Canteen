import axios, { AxiosError } from "axios"
import type { ApiError } from "./types"

const TOKEN_KEY = "cantine_admin_token"

export function getToken(): string | null {
  return localStorage.getItem(TOKEN_KEY)
}

export function setToken(token: string): void {
  localStorage.setItem(TOKEN_KEY, token)
}

export function clearToken(): void {
  localStorage.removeItem(TOKEN_KEY)
}

export const api = axios.create({
  baseURL: import.meta.env.VITE_API_URL ?? "http://localhost:8000/api/v1",
})

api.interceptors.request.use((config) => {
  const token = getToken()

  if (token) {
    config.headers.Authorization = `Bearer ${token}`
  }

  return config
})

// Un seul point d'écoute : le contexte d'auth s'y abonne pour se déconnecter
// proprement dès que le token est rejeté par l'API (expiré ou invalide).
type UnauthorizedListener = () => void
let unauthorizedListener: UnauthorizedListener | null = null

export function onUnauthorized(listener: UnauthorizedListener): void {
  unauthorizedListener = listener
}

api.interceptors.response.use(
  (response) => response,
  (error: AxiosError) => {
    if (error.response?.status === 401) {
      unauthorizedListener?.()
    }

    return Promise.reject(error)
  },
)

/** Traduit une erreur FastAPI (chaîne, ou liste d'erreurs de validation Pydantic) en un message lisible. */
export function extractErrorMessage(error: unknown, fallback = "Une erreur est survenue."): string {
  if (axios.isAxiosError(error)) {
    const data = error.response?.data as ApiError | undefined

    if (typeof data?.detail === "string") {
      return data.detail
    }

    if (Array.isArray(data?.detail) && data.detail.length > 0) {
      return data.detail.map((item) => item.msg).join(" · ")
    }

    if (error.code === "ERR_NETWORK") {
      return "Impossible de joindre le serveur. Vérifiez que l'API tourne bien."
    }
  }

  return fallback
}
