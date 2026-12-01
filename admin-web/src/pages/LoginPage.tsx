import { useState, type FormEvent } from "react"
import { useNavigate } from "react-router-dom"
import {
  AlertCircle,
  CalendarCheck,
  Eye,
  EyeOff,
  Fingerprint,
  ShieldCheck,
  UtensilsCrossed,
  Wallet,
} from "lucide-react"
import { useAuth } from "../context/AuthContext"
import { Button } from "../components/ui/Button"

const HIGHLIGHTS = [
  { icon: Fingerprint, label: "Empreinte digitale" },
  { icon: Wallet, label: "Budgets" },
  { icon: CalendarCheck, label: "Menus et commandes" },
  { icon: ShieldCheck, label: "Rôles et accès" },
]

export function LoginPage() {
  const { login } = useAuth()
  const navigate = useNavigate()

  const [email, setEmail] = useState("")
  const [password, setPassword] = useState("")
  const [showPassword, setShowPassword] = useState(false)
  const [error, setError] = useState<string | null>(null)
  const [loading, setLoading] = useState(false)

  const handleSubmit = async (event: FormEvent) => {
    event.preventDefault()
    setError(null)
    setLoading(true)

    try {
      const user = await login(email, password)

      if (user.role !== "ADMIN") {
        setError(
          "Accès réservé aux administrateurs. Les autres comptes utilisent l'application mobile.",
        )
        return
      }

      navigate("/", { replace: true })
    } catch (err) {
      setError(err instanceof Error ? err.message : "Connexion impossible.")
    } finally {
      setLoading(false)
    }
  }

  return (
    <div className="flex min-h-screen bg-ink-950">
      {/* Panneau de marque */}
      <div className="relative hidden w-1/2 overflow-hidden lg:flex lg:flex-col lg:justify-between lg:p-12">
        <div
          className="absolute inset-0 bg-gradient-to-br from-ember-600 via-ember-700 to-ink-950"
          aria-hidden
        />
        <div
          className="absolute -left-24 -top-24 h-96 w-96 rounded-full bg-ember-400/30 blur-3xl"
          aria-hidden
        />
        <div
          className="absolute bottom-0 right-0 h-80 w-80 rounded-full bg-ink-900/40 blur-3xl"
          aria-hidden
        />

        <div className="relative flex items-center gap-2.5">
          <div className="flex h-10 w-10 items-center justify-center rounded-xl bg-white/15 text-white ring-1 ring-white/20">
            <UtensilsCrossed className="h-5 w-5" />
          </div>
          <span className="font-display text-xl italic text-white">Cantine</span>
        </div>

        <div className="relative max-w-md">
          <p className="font-display text-4xl italic leading-tight text-white">
            Gérez la cantine.
          </p>
          <p className="mt-4 text-base leading-relaxed text-ember-100/90">
            Employés, repas, commandes et budgets au même endroit.
          </p>

          <div className="mt-8 grid grid-cols-2 gap-3">
            {HIGHLIGHTS.map(({ icon: Icon, label }) => (
              <div
                key={label}
                className="flex items-center gap-2.5 rounded-xl bg-white/10 px-3.5 py-3 text-sm font-medium text-white ring-1 ring-white/10 backdrop-blur-sm"
              >
                <Icon className="h-4 w-4 shrink-0 text-ember-200" />
                {label}
              </div>
            ))}
          </div>
        </div>

        <p className="relative text-sm text-ember-100/70">
          Accès réservé aux administrateurs.
        </p>
      </div>

      {/* Formulaire */}
      <div className="flex w-full flex-col items-center justify-center bg-ink-50 px-6 lg:w-1/2">
        <div className="w-full max-w-sm">
          <div className="mb-8 flex items-center gap-2.5 lg:hidden">
            <div className="flex h-9 w-9 items-center justify-center rounded-xl bg-ember-500 text-white">
              <UtensilsCrossed className="h-5 w-5" />
            </div>
            <span className="font-display text-lg italic text-ink-900">Cantine</span>
          </div>

          <h1 className="text-2xl font-bold text-ink-900">Connexion</h1>
          <p className="mt-1.5 text-sm text-ink-500">
            Espace administrateur.
          </p>

          <form onSubmit={handleSubmit} className="mt-8 space-y-4">
            <label className="block">
              <span className="mb-1.5 block text-sm font-medium text-ink-700">Email</span>
              <input
                type="email"
                required
                autoFocus
                autoComplete="username"
                value={email}
                onChange={(event) => setEmail(event.target.value)}
                placeholder="admin@example.com"
                className="h-11 w-full rounded-lg border border-ink-200 bg-white px-3.5 text-sm text-ink-900 placeholder:text-ink-400 transition-colors focus:border-ember-500 focus:outline-none focus:ring-2 focus:ring-ember-500/30"
              />
            </label>

            <label className="block">
              <span className="mb-1.5 block text-sm font-medium text-ink-700">Mot de passe</span>
              <div className="relative">
                <input
                  type={showPassword ? "text" : "password"}
                  required
                  autoComplete="current-password"
                  value={password}
                  onChange={(event) => setPassword(event.target.value)}
                  placeholder="••••••••"
                  className="h-11 w-full rounded-lg border border-ink-200 bg-white px-3.5 pr-10 text-sm text-ink-900 placeholder:text-ink-400 transition-colors focus:border-ember-500 focus:outline-none focus:ring-2 focus:ring-ember-500/30"
                />
                <button
                  type="button"
                  onClick={() => setShowPassword((value) => !value)}
                  className="absolute right-3 top-1/2 -translate-y-1/2 text-ink-400 hover:text-ink-600"
                  tabIndex={-1}
                >
                  {showPassword ? <EyeOff className="h-4 w-4" /> : <Eye className="h-4 w-4" />}
                </button>
              </div>
            </label>

            {error && (
              <div className="flex items-start gap-2.5 rounded-lg border border-red-200 bg-red-50 px-3.5 py-3 text-sm text-red-700">
                <AlertCircle className="mt-0.5 h-4 w-4 shrink-0" />
                <p className="leading-snug">{error}</p>
              </div>
            )}

            <Button type="submit" size="lg" className="w-full" loading={loading}>
              Se connecter
            </Button>
          </form>
        </div>
      </div>
    </div>
  )
}
