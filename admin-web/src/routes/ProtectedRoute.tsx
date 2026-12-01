import type { ReactNode } from "react"
import { Navigate } from "react-router-dom"
import { Loader2, UtensilsCrossed } from "lucide-react"
import { useAuth } from "../context/AuthContext"

function FullScreenLoader() {
  return (
    <div className="flex h-screen flex-col items-center justify-center gap-3 bg-ink-950 text-white">
      <UtensilsCrossed className="h-8 w-8 text-ember-400" />
      <Loader2 className="h-5 w-5 animate-spin text-ink-400" />
    </div>
  )
}

export function ProtectedRoute({ children }: { children: ReactNode }) {
  const { status, user, logout } = useAuth()

  if (status === "loading") {
    return <FullScreenLoader />
  }

  if (status === "unauthenticated" || !user) {
    return <Navigate to="/connexion" replace />
  }

  // Défense en profondeur : cette application est réservée aux ADMIN — un
  // Meal Manager ou un Employé est déjà refusé à la connexion, mais un token
  // dont le rôle a changé entre-temps ne doit pas non plus passer ici.
  if (user.role !== "ADMIN") {
    logout()
    return <Navigate to="/connexion" replace />
  }

  return children
}
