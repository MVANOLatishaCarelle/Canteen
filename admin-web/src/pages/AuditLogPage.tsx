import { useEffect, useState } from "react"
import { AlertTriangle, ChevronDown, History, RefreshCw, Search } from "lucide-react"
import { AdminLayout } from "../components/layout/AdminLayout"
import { Card } from "../components/ui/Card"
import { Button } from "../components/ui/Button"
import { Avatar } from "../components/ui/Avatar"
import { EmptyState, PageSpinner } from "../components/ui/States"
import { listAuditLogs } from "../api/auditLogs"
import { extractErrorMessage } from "../api/client"
import { formatDateTime } from "../lib/format"
import { ROLE_LABELS } from "../lib/roles"
import type { AuditLogEntry, UserRole } from "../api/types"

const ACTION_GROUPS: { value: string; label: string }[] = [
  { value: "", label: "Toutes les actions" },
  { value: "employee", label: "Employés" },
  { value: "product", label: "Produits" },
  { value: "category", label: "Catégories" },
  { value: "budget", label: "Budgets" },
  { value: "meal", label: "Repas" },
  { value: "consumption", label: "Consommations" },
  { value: "user", label: "Comptes" },
]

export function AuditLogPage() {
  const [search, setSearch] = useState("")
  const [debouncedSearch, setDebouncedSearch] = useState("")
  const [action, setAction] = useState("")
  const [dateFrom, setDateFrom] = useState("")
  const [dateTo, setDateTo] = useState("")

  const [logs, setLogs] = useState<AuditLogEntry[]>([])
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState<string | null>(null)

  useEffect(() => {
    const id = window.setTimeout(() => setDebouncedSearch(search.trim()), 300)
    return () => window.clearTimeout(id)
  }, [search])

  const load = () => {
    setLoading(true)
    setError(null)

    listAuditLogs({
      search: debouncedSearch || undefined,
      action: action || undefined,
      date_from: dateFrom || undefined,
      date_to: dateTo || undefined,
      limit: 200,
    })
      .then(setLogs)
      .catch((err) => setError(extractErrorMessage(err, "Impossible de charger l'historique.")))
      .finally(() => setLoading(false))
  }

  useEffect(load, [debouncedSearch, action, dateFrom, dateTo])

  return (
    <AdminLayout title="Audit" description="Qui a fait quoi, et quand, sur la console d'administration.">
      <div className="space-y-5">
        <Card>
          <div className="flex flex-col gap-3 border-b border-ink-100 px-6 py-4 sm:flex-row sm:items-center sm:flex-wrap">
            <div className="relative flex-1 sm:max-w-xs">
              <Search className="pointer-events-none absolute left-3 top-1/2 h-4 w-4 -translate-y-1/2 text-ink-400" />
              <input
                value={search}
                onChange={(event) => setSearch(event.target.value)}
                placeholder="Rechercher une action, un compte…"
                className="h-9 w-full rounded-lg border border-ink-200 bg-white pl-9 pr-3 text-sm text-ink-900 placeholder:text-ink-400 focus:border-ember-500 focus:outline-none focus:ring-2 focus:ring-ember-500/30"
              />
            </div>
            <div className="relative w-full sm:w-52">
              <select
                value={action}
                onChange={(event) => setAction(event.target.value)}
                className="h-9 w-full appearance-none rounded-lg border border-ink-200 bg-white pl-3 pr-9 text-sm text-ink-900 focus:border-ember-500 focus:outline-none focus:ring-2 focus:ring-ember-500/30"
              >
                {ACTION_GROUPS.map((group) => (
                  <option key={group.value} value={group.value}>
                    {group.label}
                  </option>
                ))}
              </select>
              <ChevronDown className="pointer-events-none absolute right-3 top-1/2 h-4 w-4 -translate-y-1/2 text-ink-400" />
            </div>
            <input
              type="date"
              value={dateFrom}
              onChange={(event) => setDateFrom(event.target.value)}
              className="h-9 rounded-lg border border-ink-200 bg-white px-3 text-sm text-ink-900 focus:border-ember-500 focus:outline-none focus:ring-2 focus:ring-ember-500/30"
            />
            <span className="text-sm text-ink-400">→</span>
            <input
              type="date"
              value={dateTo}
              onChange={(event) => setDateTo(event.target.value)}
              className="h-9 rounded-lg border border-ink-200 bg-white px-3 text-sm text-ink-900 focus:border-ember-500 focus:outline-none focus:ring-2 focus:ring-ember-500/30"
            />
          </div>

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
          ) : logs.length === 0 ? (
            <EmptyState
              icon={<History className="h-6 w-6" />}
              title="Aucune action ne correspond"
              description="Essayez d'élargir la recherche ou la période."
            />
          ) : (
            <ul className="divide-y divide-ink-50">
              {logs.map((entry) => (
                <li key={entry.id} className="flex items-start gap-3 px-6 py-3.5">
                  <Avatar
                    email={entry.actor_label}
                    role={(entry.actor_role as UserRole) ?? "EMPLOYEE"}
                    size="sm"
                  />
                  <div className="min-w-0 flex-1">
                    <div className="flex flex-wrap items-baseline gap-x-2">
                      <span className="font-medium text-ink-900">{entry.actor_label}</span>
                      {entry.actor_role && (
                        <span className="text-xs text-ink-400">{ROLE_LABELS[entry.actor_role]}</span>
                      )}
                      <span className="text-xs text-ink-400">{formatDateTime(entry.created_at)}</span>
                    </div>
                    <p className="mt-0.5 text-sm text-ink-600">
                      <span className="text-ink-400">→</span> {entry.description}
                    </p>
                  </div>
                </li>
              ))}
            </ul>
          )}
        </Card>
      </div>
    </AdminLayout>
  )
}
