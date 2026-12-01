import { useEffect, useMemo, useState } from "react"
import {
  AlertTriangle,
  Pencil,
  Plus,
  Power,
  PowerOff,
  RefreshCw,
  Search,
  UserCog,
  Users as UsersIcon,
  ShieldCheck,
} from "lucide-react"
import { AdminLayout } from "../components/layout/AdminLayout"
import { Card } from "../components/ui/Card"
import { Button } from "../components/ui/Button"
import { Avatar } from "../components/ui/Avatar"
import { StatusBadge } from "../components/ui/Badge"
import { EmptyState, PageSpinner } from "../components/ui/States"
import { ConfirmDialog } from "../components/ui/ConfirmDialog"
import { UserFormModal } from "../components/users/UserFormModal"
import { useAuth } from "../context/AuthContext"
import { useToast } from "../context/ToastContext"
import { listUsers, setUserActive } from "../api/users"
import { extractErrorMessage } from "../api/client"
import { NEW_ACCOUNT_LABEL, ROLE_LABELS_PLURAL } from "../lib/roles"
import type { User, UserRole } from "../api/types"

const TABS: { role: UserRole; label: string; icon: typeof UsersIcon }[] = [
  { role: "EMPLOYEE", label: ROLE_LABELS_PLURAL.EMPLOYEE, icon: UsersIcon },
  { role: "MEAL_MANAGER", label: ROLE_LABELS_PLURAL.MEAL_MANAGER, icon: UserCog },
  { role: "ADMIN", label: ROLE_LABELS_PLURAL.ADMIN, icon: ShieldCheck },
]

const TAB_DESCRIPTIONS: Record<UserRole, string> = {
  EMPLOYEE: "Comptes des employés pouvant commander et consommer au comptoir.",
  MEAL_MANAGER: "Comptes gérant les produits, les menus et les commandes.",
  ADMIN: "Comptes disposant d'un accès complet à la console d'administration.",
}

type StatusFilter = "ALL" | "ACTIVE" | "INACTIVE"

export function UsersPage() {
  const { user: currentUser } = useAuth()
  const toast = useToast()

  const [activeRole, setActiveRole] = useState<UserRole>("EMPLOYEE")
  const [search, setSearch] = useState("")
  const [debouncedSearch, setDebouncedSearch] = useState("")
  const [statusFilter, setStatusFilter] = useState<StatusFilter>("ALL")

  const [users, setUsers] = useState<User[]>([])
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState<string | null>(null)

  const [formState, setFormState] = useState<{ mode: "create" | "edit"; user?: User } | null>(null)
  const [statusTarget, setStatusTarget] = useState<{ user: User; nextActive: boolean } | null>(null)
  const [statusLoading, setStatusLoading] = useState(false)

  useEffect(() => {
    const id = window.setTimeout(() => setDebouncedSearch(search.trim()), 300)
    return () => window.clearTimeout(id)
  }, [search])

  const load = () => {
    setLoading(true)
    setError(null)

    listUsers({
      role: activeRole,
      search: debouncedSearch || undefined,
      is_active: statusFilter === "ALL" ? undefined : statusFilter === "ACTIVE",
      limit: 200,
    })
      .then(setUsers)
      .catch((err) => setError(extractErrorMessage(err, "Impossible de charger les comptes.")))
      .finally(() => setLoading(false))
  }

  useEffect(load, [activeRole, debouncedSearch, statusFilter])

  const activeTab = useMemo(() => TABS.find((tab) => tab.role === activeRole)!, [activeRole])

  const handleToggleStatus = async () => {
    if (!statusTarget) return

    setStatusLoading(true)

    try {
      await setUserActive(statusTarget.user.id, statusTarget.nextActive)
      toast.success(
        statusTarget.nextActive
          ? `${statusTarget.user.email} a été réactivé.`
          : `${statusTarget.user.email} a été désactivé.`,
      )
      setStatusTarget(null)
      load()
    } catch (err) {
      toast.error(extractErrorMessage(err, "Action impossible."))
    } finally {
      setStatusLoading(false)
    }
  }

  return (
    <AdminLayout title="Utilisateurs" description="Créez et gérez les comptes de l'application.">
      <div className="space-y-5">
        {/* Tabs */}
        <div className="flex flex-wrap items-center gap-2">
          {TABS.map((tab) => {
            const isActive = tab.role === activeRole
            return (
              <button
                key={tab.role}
                onClick={() => setActiveRole(tab.role)}
                className={`flex items-center gap-2 rounded-xl border px-4 py-2.5 text-sm font-semibold transition-colors ${
                  isActive
                    ? "border-ember-300 bg-ember-50 text-ember-700"
                    : "border-transparent bg-white text-ink-500 hover:bg-ink-100"
                }`}
              >
                <tab.icon className="h-4 w-4" />
                {tab.label}
              </button>
            )
          })}
        </div>

        <Card>
          <div className="flex flex-col gap-4 border-b border-ink-100 px-6 py-5 sm:flex-row sm:items-center sm:justify-between">
            <div>
              <h2 className="font-semibold text-ink-900">{activeTab.label}</h2>
              <p className="mt-0.5 text-sm text-ink-500">{TAB_DESCRIPTIONS[activeRole]}</p>
            </div>
            <Button onClick={() => setFormState({ mode: "create" })}>
              <Plus className="h-4 w-4" />
              {NEW_ACCOUNT_LABEL[activeRole]}
            </Button>
          </div>

          {/* Toolbar */}
          <div className="flex flex-col gap-3 border-b border-ink-100 px-6 py-4 sm:flex-row sm:items-center">
            <div className="relative flex-1 sm:max-w-xs">
              <Search className="pointer-events-none absolute left-3 top-1/2 h-4 w-4 -translate-y-1/2 text-ink-400" />
              <input
                value={search}
                onChange={(event) => setSearch(event.target.value)}
                placeholder="Rechercher par email…"
                className="h-9 w-full rounded-lg border border-ink-200 bg-white pl-9 pr-3 text-sm text-ink-900 placeholder:text-ink-400 focus:border-ember-500 focus:outline-none focus:ring-2 focus:ring-ember-500/30"
              />
            </div>
            <div className="flex gap-1.5">
              {(
                [
                  { key: "ALL", label: "Tous" },
                  { key: "ACTIVE", label: "Actifs" },
                  { key: "INACTIVE", label: "Désactivés" },
                ] as const
              ).map((option) => (
                <button
                  key={option.key}
                  onClick={() => setStatusFilter(option.key)}
                  className={`rounded-lg px-3 py-1.5 text-sm font-medium transition-colors ${
                    statusFilter === option.key
                      ? "bg-ink-900 text-white"
                      : "text-ink-500 hover:bg-ink-100"
                  }`}
                >
                  {option.label}
                </button>
              ))}
            </div>
          </div>

          {/* Table */}
          {loading ? (
            <PageSpinner />
          ) : error ? (
            <div className="flex flex-col items-center gap-3 px-6 py-14 text-center">
              <AlertTriangle className="h-8 w-8 text-red-500" />
              <p className="font-semibold text-ink-700">{error}</p>
              <Button variant="outline" size="sm" onClick={load}>
                <RefreshCw className="h-4 w-4" />
                Réessayer
              </Button>
            </div>
          ) : users.length === 0 ? (
            <EmptyState
              icon={<activeTab.icon className="h-6 w-6" />}
              title="Aucun compte ne correspond"
              description={
                debouncedSearch || statusFilter !== "ALL"
                  ? "Essayez d'ajuster la recherche ou le filtre."
                  : `Aucun ${ROLE_LABELS_PLURAL[activeRole].toLowerCase()} pour l'instant.`
              }
            />
          ) : (
            <table className="w-full text-sm">
              <thead>
                <tr className="border-b border-ink-100 text-left text-xs font-semibold uppercase tracking-wide text-ink-500">
                  <th className="px-6 py-3">Compte</th>
                  <th className="px-6 py-3">Statut</th>
                  <th className="px-6 py-3 text-right">Actions</th>
                </tr>
              </thead>
              <tbody>
                {users.map((user) => {
                  const isSelf = user.id === currentUser?.id

                  return (
                    <tr key={user.id} className="border-b border-ink-50 last:border-0 hover:bg-ink-50/60">
                      <td className="px-6 py-3.5">
                        <div className="flex items-center gap-3">
                          <Avatar email={user.email} role={user.role} size="sm" />
                          <div>
                            <p className="font-medium text-ink-900">{user.email}</p>
                            {isSelf && <p className="text-xs text-ember-600">Votre compte</p>}
                          </div>
                        </div>
                      </td>
                      <td className="px-6 py-3.5">
                        <StatusBadge active={user.is_active} />
                      </td>
                      <td className="px-6 py-3.5">
                        <div className="flex justify-end gap-1.5">
                          <Button
                            variant="ghost"
                            size="sm"
                            onClick={() => setFormState({ mode: "edit", user })}
                            title="Modifier"
                          >
                            <Pencil className="h-4 w-4" />
                          </Button>
                          <Button
                            variant="ghost"
                            size="sm"
                            disabled={isSelf}
                            title={
                              isSelf
                                ? "Action indisponible sur votre propre compte"
                                : user.is_active
                                  ? "Désactiver"
                                  : "Réactiver"
                            }
                            className={user.is_active ? "hover:bg-red-50 hover:text-red-600" : "hover:bg-leaf-50 hover:text-leaf-700"}
                            onClick={() =>
                              setStatusTarget({ user, nextActive: !user.is_active })
                            }
                          >
                            {user.is_active ? <PowerOff className="h-4 w-4" /> : <Power className="h-4 w-4" />}
                          </Button>
                        </div>
                      </td>
                    </tr>
                  )
                })}
              </tbody>
            </table>
          )}
        </Card>
      </div>

      {formState && (
        <UserFormModal
          mode={formState.mode}
          user={formState.user}
          defaultRole={activeRole}
          currentUserId={currentUser?.id}
          onClose={() => setFormState(null)}
          onSaved={(message) => {
            toast.success(message)
            setFormState(null)
            load()
          }}
          onError={(message) => toast.error(message)}
        />
      )}

      <ConfirmDialog
        open={statusTarget !== null}
        tone={statusTarget?.nextActive ? "primary" : "danger"}
        title={statusTarget?.nextActive ? "Réactiver ce compte ?" : "Désactiver ce compte ?"}
        description={
          statusTarget?.nextActive
            ? `${statusTarget?.user.email} retrouvera l'accès à l'application.`
            : `${statusTarget?.user.email} ne pourra plus se connecter tant que le compte n'est pas réactivé.`
        }
        confirmLabel={statusTarget?.nextActive ? "Réactiver" : "Désactiver"}
        loading={statusLoading}
        onConfirm={handleToggleStatus}
        onCancel={() => setStatusTarget(null)}
      />
    </AdminLayout>
  )
}
