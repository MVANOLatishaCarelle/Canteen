import { useEffect, useMemo, useRef, useState } from "react"
import { AlertTriangle, RefreshCw, Search, Smartphone, Wallet } from "lucide-react"
import { AdminLayout } from "../components/layout/AdminLayout"
import { Card } from "../components/ui/Card"
import { Button } from "../components/ui/Button"
import { SegmentedControl } from "../components/ui/SegmentedControl"
import { EmptyState, PageSpinner } from "../components/ui/States"
import { listAllBudgets } from "../api/budgets"
import { extractErrorMessage } from "../api/client"
import { formatAmount, monthLabel } from "../lib/format"
import type { MonthlyBudget } from "../api/types"

const today = new Date()

type PeriodMode = "month" | "all"

const PERIOD_OPTIONS = [
  ["month", "Un mois"],
  ["all", "Tous les mois"],
] as const

const inputClasses =
  "h-9 rounded-lg border border-ink-200 bg-white px-3 text-sm text-ink-900 focus:border-ember-500 focus:outline-none focus:ring-2 focus:ring-ember-500/30"

/**
 * Plafonds mensuels, en consultation seulement : chaque employé fixe les siens
 * depuis l'application mobile (Finances → Budget).
 */
export function BudgetsPage() {
  const [periodMode, setPeriodMode] = useState<PeriodMode>("month")
  const [year, setYear] = useState(today.getFullYear())
  const [month, setMonth] = useState(today.getMonth() + 1)
  const [search, setSearch] = useState("")

  const [budgets, setBudgets] = useState<MonthlyBudget[]>([])
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState<string | null>(null)

  const showAllMonths = periodMode === "all"

  // Seule la dernière requête compte : changer vite de filtre ne doit pas
  // laisser une réponse plus lente (« Tous les mois ») écraser la plus récente.
  const requestId = useRef(0)

  const load = () => {
    const current = ++requestId.current
    setLoading(true)
    setError(null)

    listAllBudgets(showAllMonths ? {} : { year, month })
      .then((list) => {
        if (current === requestId.current) setBudgets(list)
      })
      .catch((err) => {
        if (current === requestId.current) setError(extractErrorMessage(err, "Impossible de charger les plafonds."))
      })
      .finally(() => {
        if (current === requestId.current) setLoading(false)
      })
  }

  useEffect(load, [showAllMonths, year, month])

  const normalizedSearch = search.trim().toLowerCase()

  const filteredBudgets = useMemo(() => {
    if (!normalizedSearch) return budgets

    return budgets.filter((budget) => {
      const employee = budget.employee
      return (
        employee.first_name.toLowerCase().includes(normalizedSearch) ||
        employee.last_name.toLowerCase().includes(normalizedSearch) ||
        employee.employee_code.toLowerCase().includes(normalizedSearch)
      )
    })
  }, [budgets, normalizedSearch])

  const monthValue = `${year}-${String(month).padStart(2, "0")}`

  const handleMonthChange = (value: string) => {
    const [y, m] = value.split("-").map(Number)
    if (!y || !m) return
    setYear(y)
    setMonth(m)
  }

  const emptyTitle = normalizedSearch
    ? "Aucun plafond ne correspond à la recherche"
    : showAllMonths
      ? "Aucun plafond enregistré"
      : `Aucun plafond pour ${monthLabel(year, month)}`

  return (
    <AdminLayout title="Budgets" description="Plafonds mensuels de consommation par employé.">
      <div className="space-y-5">
        <Card>
          <div className="flex flex-col gap-1 border-b border-ink-100 px-6 py-5">
            <h2 className="font-semibold text-ink-900">Plafonds mensuels</h2>
            <p className="flex items-center gap-1.5 text-sm text-ink-500">
              <Smartphone className="h-4 w-4 shrink-0 text-ink-400" />
              Chaque employé fixe ses plafonds depuis l'application mobile (Finances → Budget). Ils sont consultables
              ici.
            </p>
          </div>

          <div className="flex flex-col gap-3 border-b border-ink-100 px-6 py-4 sm:flex-row sm:flex-wrap sm:items-center">
            <div className="relative flex-1 sm:max-w-xs">
              <Search className="pointer-events-none absolute left-3 top-1/2 h-4 w-4 -translate-y-1/2 text-ink-400" />
              <input
                value={search}
                onChange={(event) => setSearch(event.target.value)}
                placeholder="Nom ou matricule…"
                className="h-9 w-full rounded-lg border border-ink-200 bg-white pl-9 pr-3 text-sm text-ink-900 placeholder:text-ink-400 focus:border-ember-500 focus:outline-none focus:ring-2 focus:ring-ember-500/30"
              />
            </div>

            <div className="flex flex-wrap items-center gap-2">
              <SegmentedControl label="Période" value={periodMode} options={PERIOD_OPTIONS} onChange={setPeriodMode} />

              {!showAllMonths && (
                <input
                  type="month"
                  aria-label="Mois"
                  value={monthValue}
                  onChange={(event) => handleMonthChange(event.target.value)}
                  className={inputClasses}
                />
              )}
            </div>

            {!loading && !error && (
              <p className="text-xs text-ink-400 sm:ml-auto">
                {filteredBudgets.length} plafond{filteredBudgets.length > 1 ? "s" : ""}
              </p>
            )}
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
          ) : filteredBudgets.length === 0 ? (
            <EmptyState
              icon={<Wallet className="h-6 w-6" />}
              title={emptyTitle}
              description={
                normalizedSearch ? undefined : "Les plafonds apparaissent ici dès qu'un employé les fixe dans l'application."
              }
            />
          ) : (
            <div className="overflow-x-auto">
              <table className="w-full text-sm">
                <thead>
                  <tr className="border-b border-ink-100 text-left text-xs font-semibold uppercase tracking-wide text-ink-500">
                    <th className="px-6 py-3">Employé</th>
                    {showAllMonths && <th className="px-3 py-3">Mois</th>}
                    <th className="px-3 py-3 text-right">Petit-déjeuner</th>
                    <th className="px-3 py-3 text-right">Déjeuner</th>
                    <th className="px-3 py-3 text-right">Avocat</th>
                    <th className="px-6 py-3 text-right">Global</th>
                  </tr>
                </thead>
                <tbody>
                  {filteredBudgets.map((budget) => (
                    <tr key={budget.id} className="border-b border-ink-50 last:border-0 hover:bg-ink-50/60">
                      <td className="px-6 py-3.5">
                        <p className="font-medium text-ink-900">
                          {budget.employee.first_name} {budget.employee.last_name}
                        </p>
                        <p className="text-xs text-ink-400">{budget.employee.employee_code}</p>
                      </td>
                      {showAllMonths && (
                        <td className="whitespace-nowrap px-3 py-3.5 capitalize text-ink-700">
                          {monthLabel(budget.year, budget.month)}
                        </td>
                      )}
                      <td className="whitespace-nowrap px-3 py-3.5 text-right text-ink-700">
                        {formatAmount(budget.breakfast_limit)}
                      </td>
                      <td className="whitespace-nowrap px-3 py-3.5 text-right text-ink-700">
                        {formatAmount(budget.lunch_limit)}
                      </td>
                      <td className="whitespace-nowrap px-3 py-3.5 text-right text-ink-700">
                        {formatAmount(budget.avocado_limit)}
                      </td>
                      <td className="whitespace-nowrap px-6 py-3.5 text-right text-ink-700">
                        {budget.global_limit !== null ? formatAmount(budget.global_limit) : "—"}
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          )}
        </Card>
      </div>
    </AdminLayout>
  )
}
