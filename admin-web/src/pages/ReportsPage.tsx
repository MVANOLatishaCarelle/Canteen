import { useCallback, useEffect, useMemo, useRef, useState } from "react"
import {
  AlertTriangle,
  Building2,
  CalendarRange,
  ChevronsDownUp,
  ChevronsUpDown,
  Download,
  ReceiptText,
  RefreshCw,
  ShoppingBag,
  Users as UsersIcon,
  Wallet,
} from "lucide-react"
import { AdminLayout } from "../components/layout/AdminLayout"
import { Card } from "../components/ui/Card"
import { Button } from "../components/ui/Button"
import { Badge } from "../components/ui/Badge"
import { CollapsibleCardHeader, CollapsibleSection } from "../components/ui/Collapsible"
import { SegmentedControl } from "../components/ui/SegmentedControl"
import { EmptyState, PageSpinner } from "../components/ui/States"
import { StatCard } from "../components/ui/StatCard"
import { EmployeePicker } from "../components/reports/EmployeePicker"
import { useToast } from "../context/ToastContext"
import {
  downloadDeductionReportCsv,
  downloadEmployeeReportCsv,
  downloadMonthlyReportCsv,
  fetchDeductionReport,
  fetchEmployeeReport,
  fetchMonthlyReport,
  type ReportPeriod,
} from "../api/reports"
import { extractErrorMessage } from "../api/client"
import {
  formatAmount,
  formatNumber,
  monthKey,
  monthKeyLabel,
  monthLabel,
  parseMonthKey,
  shiftMonthKey,
} from "../lib/format"
import { BUDGET_CATEGORY_LABELS, BUDGET_CATEGORY_ORDER } from "../lib/budgetCategories"
import { useCollapsedSections } from "../lib/useCollapsedSections"
import type { Employee, MonthTotal } from "../api/types"

const today = new Date()
const CURRENT_MONTH = monthKey(today.getFullYear(), today.getMonth() + 1)

type PeriodMode = ReportPeriod["mode"]

const PERIOD_OPTIONS = [
  ["month", "Un mois"],
  ["range", "Plusieurs mois"],
  ["all", "Tout"],
] as const

/** Cartes et sous-sections repliables, mémorisées dans ce navigateur. */
const SECTION = {
  monthly: "report-monthly",
  monthlyDepartments: "report-monthly-departments",
  monthlyMonths: "report-monthly-months",
  monthlyEmployees: "report-monthly-employees",
  employee: "report-employee",
  employeeMonths: "report-employee-months",
  deductions: "report-deductions",
} as const

const REPORT_CARDS = [SECTION.monthly, SECTION.employee, SECTION.deductions]

/** « 1 employé », « 12 employés ». */
function countLabel(count: number, singular: string, plural = `${singular}s`): string {
  return `${formatNumber(count)} ${count > 1 ? plural : singular}`
}

const inputClasses =
  "h-9 rounded-lg border border-ink-200 bg-white px-3 text-sm text-ink-900 focus:border-ember-500 focus:outline-none focus:ring-2 focus:ring-ember-500/30"

/** Nombre de mois de `from` à `to`, bornes incluses. */
function monthCount(from: string, to: string): number {
  const first = parseMonthKey(from)
  const last = parseMonthKey(to)
  if (!first || !last) return 0
  return (last.year - first.year) * 12 + (last.month - first.month) + 1
}

/**
 * Charge un rapport à chaque changement de `arg` (à mémoïser) ; `null` = rien
 * à charger. Seule la dernière requête compte : passer vite d'une période à
 * l'autre ne laisse pas une réponse lente (« Tout ») écraser la plus récente.
 */
function useReport<A, T>(fetcher: (arg: A) => Promise<T>, arg: A | null, fallbackError: string) {
  const [data, setData] = useState<T | null>(null)
  const [loading, setLoading] = useState(arg !== null)
  const [error, setError] = useState<string | null>(null)
  const requestId = useRef(0)

  const load = useCallback(() => {
    const current = ++requestId.current

    if (arg === null) {
      setData(null)
      setError(null)
      setLoading(false)
      return
    }

    setLoading(true)
    setError(null)

    fetcher(arg)
      .then((result) => {
        if (current === requestId.current) setData(result)
      })
      .catch((err) => {
        if (current === requestId.current) setError(extractErrorMessage(err, fallbackError))
      })
      .finally(() => {
        if (current === requestId.current) setLoading(false)
      })
  }, [fetcher, arg, fallbackError])

  useEffect(load, [load])

  return { data, loading, error, reload: load }
}

interface EmployeeReportRequest {
  employeeId: string
  period: ReportPeriod
}

const fetchEmployeeReportFor = ({ employeeId, period }: EmployeeReportRequest) =>
  fetchEmployeeReport(employeeId, period)

function ErrorBlock({ message, onRetry }: { message: string; onRetry: () => void }) {
  return (
    <div className="flex flex-col items-center gap-3 px-6 py-14 text-center">
      <AlertTriangle className="h-8 w-8 text-red-500" />
      <p className="font-semibold text-ink-700">{message}</p>
      <Button variant="outline" size="sm" onClick={onRetry}>
        <RefreshCw className="h-4 w-4" />
        Réessayer
      </Button>
    </div>
  )
}

/** Totaux mois par mois, du plus récent au plus ancien, avec une barre de proportion. */
function MonthTotalsTable({ months }: { months: MonthTotal[] }) {
  const max = Math.max(...months.map((line) => line.amount), 0)

  return (
    <table className="w-full text-sm">
      <tbody>
        {months.map((line) => (
          <tr key={`${line.year}-${line.month}`} className="border-b border-ink-50 last:border-0">
            <td className="whitespace-nowrap py-2 pr-3 capitalize text-ink-600">{monthLabel(line.year, line.month)}</td>
            <td className="hidden w-full py-2 pr-3 sm:table-cell">
              <div className="h-1.5 rounded-full bg-ink-100">
                <div
                  className="h-1.5 rounded-full bg-ember-400"
                  style={{ width: max > 0 ? `${(line.amount / max) * 100}%` : 0 }}
                />
              </div>
            </td>
            <td className="whitespace-nowrap py-2 pr-3 text-right text-ink-400">{formatNumber(line.count)}</td>
            <td className="whitespace-nowrap py-2 text-right font-semibold text-ink-900">{formatAmount(line.amount)}</td>
          </tr>
        ))}
      </tbody>
    </table>
  )
}

export function ReportsPage() {
  const toast = useToast()

  // --- Période -------------------------------------------------------------
  const [mode, setMode] = useState<PeriodMode>("month")
  const [month, setMonth] = useState(CURRENT_MONTH)
  const [rangeFrom, setRangeFrom] = useState(shiftMonthKey(CURRENT_MONTH, -2))
  const [rangeTo, setRangeTo] = useState(CURRENT_MONTH)

  const period = useMemo<ReportPeriod>(() => {
    if (mode === "month") return { mode, month }
    if (mode === "range") return { mode, from: rangeFrom, to: rangeTo }
    return { mode: "all" }
  }, [mode, month, rangeFrom, rangeTo])

  const multiMonth = mode !== "month"

  // L'intervalle reste toujours dans l'ordre : déplacer une borne au-delà de
  // l'autre entraîne l'autre avec elle.
  const handleRangeFrom = (value: string) => {
    if (!parseMonthKey(value)) return
    setRangeFrom(value)
    if (value > rangeTo) setRangeTo(value)
  }

  const handleRangeTo = (value: string) => {
    if (!parseMonthKey(value)) return
    setRangeTo(value)
    if (value < rangeFrom) setRangeFrom(value)
  }

  // --- Rapports ------------------------------------------------------------
  const monthly = useReport(fetchMonthlyReport, period, "Impossible de charger le rapport.")
  const deductions = useReport(fetchDeductionReport, period, "Impossible de charger le rapport de déduction.")

  const [employee, setEmployee] = useState<Employee | null>(null)
  const employeeRequest = useMemo<EmployeeReportRequest | null>(
    () => (employee ? { employeeId: employee.id, period } : null),
    [employee, period],
  )
  const employeeReport = useReport(fetchEmployeeReportFor, employeeRequest, "Impossible de charger ce rapport.")

  const handleExport = async (task: () => Promise<void>) => {
    try {
      await task()
    } catch (err) {
      toast.error(extractErrorMessage(err, "Export impossible."))
    }
  }

  // --- Libellés ------------------------------------------------------------
  const periodLabel = (() => {
    if (mode === "month") return monthKeyLabel(month)

    if (mode === "range") {
      if (rangeFrom === rangeTo) return monthKeyLabel(rangeFrom)
      return `${monthKeyLabel(rangeFrom)} – ${monthKeyLabel(rangeTo)} · ${monthCount(rangeFrom, rangeTo)} mois`
    }

    const report = monthly.data
    if (!report?.all_months || report.count === 0) return "Tout l'historique"

    return `Tout l'historique (${monthKeyLabel(report.month_from)} – ${monthKeyLabel(report.month_to)})`
  })()

  const noConsumption = multiMonth ? "Aucune consommation sur cette période." : "Aucune consommation ce mois-ci."

  const monthlyReport = monthly.data
  const deductionReport = deductions.data
  const employeeData = employeeReport.data

  // --- Replier / déplier ---------------------------------------------------
  const sections = useCollapsedSections("reports.collapsedSections")
  const allCardsCollapsed = REPORT_CARDS.every(sections.isCollapsed)
  const toggleAllCards = () => (allCardsCollapsed ? sections.expandAll() : sections.collapse(REPORT_CARDS))

  // Ce qu'affiche une carte repliée, à la place de son sous-titre.
  const monthlySummary = monthly.loading
    ? "Chargement…"
    : monthlyReport
      ? `${formatAmount(monthlyReport.total)} · ${countLabel(monthlyReport.count, "consommation")} · ${countLabel(
          monthlyReport.employee_count,
          "employé",
        )}`
      : undefined

  const employeeSummary = !employee
    ? "Aucun employé choisi"
    : employeeData && !employeeReport.loading && employeeData.employee.id === employee.id
      ? `${employee.first_name} ${employee.last_name} · ${formatAmount(employeeData.total)}`
      : `${employee.first_name} ${employee.last_name}`

  const deductionSummary = deductions.loading
    ? "Chargement…"
    : deductionReport
      ? [
          `${formatAmount(deductionReport.grand_total)} à déduire`,
          countLabel(deductionReport.employee_count, "employé"),
          deductionReport.over_limit_count > 0 && countLabel(deductionReport.over_limit_count, "dépassement"),
        ]
          .filter(Boolean)
          .join(" · ")
      : undefined

  return (
    <AdminLayout title="Rapports" description="Consommation, dépenses et montants à déduire, sur un ou plusieurs mois.">
      <div className="space-y-5">
        <Card>
          <div className="flex flex-col gap-3 px-6 py-4 lg:flex-row lg:items-center lg:justify-between">
            <p className="flex items-center gap-1.5 text-sm text-ink-500">
              <CalendarRange className="h-4 w-4 shrink-0 text-ink-400" />
              <span>
                Période affichée :
                <br />
                <span className="font-semibold text-ink-900">{periodLabel}</span>
              </span>
            </p>

            <div className="flex flex-wrap items-center gap-2">
              <SegmentedControl label="Période" value={mode} options={PERIOD_OPTIONS} onChange={setMode} />

              {mode === "month" && (
                <input
                  type="month"
                  aria-label="Mois"
                  value={month}
                  onChange={(event) => parseMonthKey(event.target.value) && setMonth(event.target.value)}
                  className={inputClasses}
                />
              )}

              {mode === "range" && (
                <div className="flex flex-wrap items-center gap-2 text-sm text-ink-500">
                  <span>Du</span>
                  <input
                    type="month"
                    aria-label="Premier mois"
                    value={rangeFrom}
                    max={rangeTo}
                    onChange={(event) => handleRangeFrom(event.target.value)}
                    className={inputClasses}
                  />
                  <span>au</span>
                  <input
                    type="month"
                    aria-label="Dernier mois"
                    value={rangeTo}
                    min={rangeFrom}
                    onChange={(event) => handleRangeTo(event.target.value)}
                    className={inputClasses}
                  />
                </div>
              )}

              <Button variant="outline" size="sm" onClick={toggleAllCards} className="h-9">
                {allCardsCollapsed ? <ChevronsUpDown className="h-4 w-4" /> : <ChevronsDownUp className="h-4 w-4" />}
                {allCardsCollapsed ? "Tout déplier" : "Tout réduire"}
              </Button>
            </div>
          </div>
        </Card>

        {/* Rapport mensuel / de la période */}
        <Card>
          <CollapsibleCardHeader
            title={multiMonth ? "Rapport de la période" : "Rapport mensuel"}
            subtitle={
              multiMonth
                ? "Consommation totale, montant total, et ventilation sur la période."
                : "Consommation totale, montant total, et ventilation du mois."
            }
            summary={monthlySummary}
            collapsed={sections.isCollapsed(SECTION.monthly)}
            onToggle={() => sections.toggle(SECTION.monthly)}
            controls={SECTION.monthly}
            action={
              <Button variant="outline" size="sm" onClick={() => handleExport(() => downloadMonthlyReportCsv(period))}>
                <Download className="h-4 w-4" />
                Exporter en CSV
              </Button>
            }
          />

          <div id={SECTION.monthly} hidden={sections.isCollapsed(SECTION.monthly)}>
            {monthly.loading ? (
              <PageSpinner />
            ) : monthly.error ? (
              <ErrorBlock message={monthly.error} onRetry={monthly.reload} />
            ) : monthlyReport ? (
              <div className="space-y-6 px-6 py-5">
                <div className="grid grid-cols-1 gap-4 sm:grid-cols-3">
                  <StatCard
                    label="Montant total"
                    value={formatAmount(monthlyReport.total)}
                    icon={<Wallet className="h-4 w-4" />}
                    accent="ember"
                  />
                  <StatCard
                    label="Consommations"
                    value={formatNumber(monthlyReport.count)}
                    icon={<ShoppingBag className="h-4 w-4" />}
                  />
                  <StatCard
                    label="Employés servis"
                    value={formatNumber(monthlyReport.employee_count)}
                    icon={<UsersIcon className="h-4 w-4" />}
                    accent="leaf"
                  />
                </div>

                <div className="grid grid-cols-1 gap-6 lg:grid-cols-2">
                  <div>
                    <h4 className="mb-2 text-sm font-semibold text-ink-700">Par catégorie</h4>
                    <table className="w-full text-sm">
                      <tbody>
                        {monthlyReport.by_category.map((line) => (
                          <tr key={line.category} className="border-b border-ink-50 last:border-0">
                            <td className="py-2 text-ink-600">{BUDGET_CATEGORY_LABELS[line.category]}</td>
                            <td className="py-2 text-right text-ink-400">{formatNumber(line.count)}</td>
                            <td className="py-2 text-right font-semibold text-ink-900">{formatAmount(line.amount)}</td>
                          </tr>
                        ))}
                      </tbody>
                    </table>
                  </div>

                  <CollapsibleSection
                    id={SECTION.monthlyDepartments}
                    title="Par département"
                    icon={<Building2 className="h-4 w-4" />}
                    meta={
                      monthlyReport.by_department.length > 0
                        ? countLabel(monthlyReport.by_department.length, "département")
                        : undefined
                    }
                    collapsed={sections.isCollapsed(SECTION.monthlyDepartments)}
                    onToggle={() => sections.toggle(SECTION.monthlyDepartments)}
                  >
                    {monthlyReport.by_department.length === 0 ? (
                      <p className="text-sm text-ink-400">{noConsumption}</p>
                    ) : (
                      <table className="w-full text-sm">
                        <tbody>
                          {monthlyReport.by_department.map((line) => (
                            <tr key={line.department ?? "none"} className="border-b border-ink-50 last:border-0">
                              <td className="py-2 text-ink-600">{line.department ?? "Non renseigné"}</td>
                              <td className="py-2 text-right text-ink-400">{formatNumber(line.count)}</td>
                              <td className="py-2 text-right font-semibold text-ink-900">{formatAmount(line.amount)}</td>
                            </tr>
                          ))}
                        </tbody>
                      </table>
                    )}
                  </CollapsibleSection>
                </div>

                {multiMonth && monthlyReport.count > 0 && (
                  <CollapsibleSection
                    id={SECTION.monthlyMonths}
                    title="Par mois"
                    meta={countLabel(monthlyReport.by_month.length, "mois", "mois")}
                    collapsed={sections.isCollapsed(SECTION.monthlyMonths)}
                    onToggle={() => sections.toggle(SECTION.monthlyMonths)}
                  >
                    <MonthTotalsTable months={monthlyReport.by_month} />
                  </CollapsibleSection>
                )}

                <CollapsibleSection
                  id={SECTION.monthlyEmployees}
                  title="Par employé"
                  meta={
                    monthlyReport.rows.length > 0
                      ? `${countLabel(monthlyReport.rows.length, "employé")}${multiMonth ? " · cumul de la période" : ""}`
                      : undefined
                  }
                  collapsed={sections.isCollapsed(SECTION.monthlyEmployees)}
                  onToggle={() => sections.toggle(SECTION.monthlyEmployees)}
                >
                  {monthlyReport.rows.length === 0 ? (
                    <p className="text-sm text-ink-400">{noConsumption}</p>
                  ) : (
                    <div className="overflow-x-auto">
                      <table className="w-full text-sm">
                        <thead>
                          <tr className="border-b border-ink-100 text-left text-xs font-semibold uppercase tracking-wide text-ink-500">
                            <th className="py-2 pr-3">Employé</th>
                            <th className="px-3 py-2 text-right">Petit-déjeuner</th>
                            <th className="px-3 py-2 text-right">Déjeuner</th>
                            <th className="px-3 py-2 text-right">Avocat</th>
                            <th className="py-2 pl-3 text-right">Total</th>
                          </tr>
                        </thead>
                        <tbody>
                          {monthlyReport.rows.map((row) => (
                            <tr key={row.employee.id} className="border-b border-ink-50 last:border-0">
                              <td className="py-2 pr-3">
                                <p className="font-medium text-ink-900">
                                  {row.employee.first_name} {row.employee.last_name}
                                </p>
                                <p className="text-xs text-ink-400">{row.employee.employee_code}</p>
                              </td>
                              <td className="whitespace-nowrap px-3 py-2 text-right text-ink-600">
                                {formatAmount(row.breakfast)}
                              </td>
                              <td className="whitespace-nowrap px-3 py-2 text-right text-ink-600">
                                {formatAmount(row.lunch)}
                              </td>
                              <td className="whitespace-nowrap px-3 py-2 text-right text-ink-600">
                                {formatAmount(row.avocado)}
                              </td>
                              <td className="whitespace-nowrap py-2 pl-3 text-right font-semibold text-ink-900">
                                {formatAmount(row.total)}
                              </td>
                            </tr>
                          ))}
                        </tbody>
                      </table>
                    </div>
                  )}
                </CollapsibleSection>
              </div>
            ) : null}
          </div>
        </Card>

        {/* Rapport par employé */}
        <Card>
          <CollapsibleCardHeader
            title="Rapport par employé"
            subtitle="Détail de la consommation d'un employé sur la période."
            summary={employeeSummary}
            collapsed={sections.isCollapsed(SECTION.employee)}
            onToggle={() => sections.toggle(SECTION.employee)}
            controls={SECTION.employee}
            action={
              employee && (
                <Button
                  variant="outline"
                  size="sm"
                  onClick={() =>
                    handleExport(() => downloadEmployeeReportCsv(employee.id, employee.employee_code, period))
                  }
                >
                  <Download className="h-4 w-4" />
                  Exporter en CSV
                </Button>
              )
            }
          />

          <div id={SECTION.employee} hidden={sections.isCollapsed(SECTION.employee)} className="space-y-5 px-6 py-5">
            <div className="max-w-md">
              <EmployeePicker value={employee} onChange={setEmployee} />
            </div>

            {!employee ? (
              <EmptyState
                icon={<ReceiptText className="h-6 w-6" />}
                title="Choisissez un employé"
                description="Recherchez-le par nom, matricule ou département."
              />
            ) : employeeReport.loading ? (
              <PageSpinner />
            ) : employeeReport.error ? (
              <ErrorBlock message={employeeReport.error} onRetry={employeeReport.reload} />
            ) : employeeData ? (
              <div className="grid grid-cols-1 gap-5 lg:grid-cols-2">
                <div className="rounded-xl border border-ink-100 bg-ink-50/60 px-5 py-4 lg:max-w-sm">
                  <p className="mb-3 font-semibold text-ink-900">
                    {employeeData.employee.first_name} {employeeData.employee.last_name}
                  </p>
                  <dl className="space-y-1.5 text-sm">
                    {BUDGET_CATEGORY_ORDER.map((category) => {
                      const line = employeeData.by_category.find((item) => item.category === category)
                      return (
                        <div key={category} className="flex justify-between text-ink-600">
                          <dt>{BUDGET_CATEGORY_LABELS[category]}</dt>
                          <dd className="tabular font-medium text-ink-900">{formatAmount(line?.amount ?? 0)}</dd>
                        </div>
                      )
                    })}
                  </dl>
                  <div className="my-3 border-t border-dashed border-ink-300" />
                  <div className="flex justify-between font-semibold text-ink-900">
                    <span>Total</span>
                    <span className="tabular">{formatAmount(employeeData.total)}</span>
                  </div>
                </div>

                {multiMonth && employeeData.count > 0 && (
                  <CollapsibleSection
                    id={SECTION.employeeMonths}
                    title="Par mois"
                    meta={countLabel(employeeData.by_month.length, "mois", "mois")}
                    collapsed={sections.isCollapsed(SECTION.employeeMonths)}
                    onToggle={() => sections.toggle(SECTION.employeeMonths)}
                  >
                    <MonthTotalsTable months={employeeData.by_month} />
                  </CollapsibleSection>
                )}

                {employeeData.count === 0 && (
                  <p className="self-center text-sm text-ink-400">{noConsumption}</p>
                )}
              </div>
            ) : null}
          </div>
        </Card>

        {/* Rapport de déduction */}
        <Card>
          <CollapsibleCardHeader
            title="Rapport de déduction"
            subtitle={
              multiMonth
                ? "Montants à retenir sur la paie, mois par mois et employé par employé."
                : "Montants à retenir sur la paie du mois, employé par employé."
            }
            summary={deductionSummary}
            collapsed={sections.isCollapsed(SECTION.deductions)}
            onToggle={() => sections.toggle(SECTION.deductions)}
            controls={SECTION.deductions}
            action={
              <Button variant="outline" size="sm" onClick={() => handleExport(() => downloadDeductionReportCsv(period))}>
                <Download className="h-4 w-4" />
                Exporter en CSV
              </Button>
            }
          />

          <div id={SECTION.deductions} hidden={sections.isCollapsed(SECTION.deductions)}>
            {deductions.loading ? (
              <PageSpinner />
            ) : deductions.error ? (
              <ErrorBlock message={deductions.error} onRetry={deductions.reload} />
            ) : deductionReport && deductionReport.rows.length === 0 ? (
              <EmptyState
                icon={<Wallet className="h-6 w-6" />}
                title={multiMonth ? "Aucune consommation sur cette période" : "Aucune consommation ce mois-ci"}
              />
            ) : deductionReport ? (
              <div className="overflow-x-auto">
                <table className="w-full text-sm">
                  <thead>
                    <tr className="border-b border-ink-100 text-left text-xs font-semibold uppercase tracking-wide text-ink-500">
                      <th className="px-6 py-3">Employé</th>
                      {multiMonth && <th className="px-3 py-3">Mois</th>}
                      <th className="px-3 py-3 text-right">Montant</th>
                      <th className="px-3 py-3 text-right">Plafond global</th>
                      <th className="px-6 py-3 text-right">Statut</th>
                    </tr>
                  </thead>
                  <tbody>
                    {deductionReport.rows.map((row) => (
                      <tr
                        key={`${row.employee.id}-${row.year}-${row.month}`}
                        className="border-b border-ink-50 last:border-0 hover:bg-ink-50/60"
                      >
                        <td className="px-6 py-3">
                          <p className="font-medium text-ink-900">
                            {row.employee.first_name} {row.employee.last_name}
                          </p>
                          <p className="text-xs text-ink-400">{row.employee.employee_code}</p>
                        </td>
                        {multiMonth && (
                          <td className="whitespace-nowrap px-3 py-3 capitalize text-ink-700">
                            {monthLabel(row.year, row.month)}
                          </td>
                        )}
                        <td className="whitespace-nowrap px-3 py-3 text-right font-semibold text-ink-900">
                          {formatAmount(row.total_to_deduct)}
                        </td>
                        <td className="whitespace-nowrap px-3 py-3 text-right text-ink-600">
                          {row.global_limit !== null ? formatAmount(row.global_limit) : "—"}
                        </td>
                        <td className="whitespace-nowrap px-6 py-3 text-right">
                          {row.over_global_limit ? (
                            <Badge className="bg-red-50 text-red-700 ring-red-200">Dépassement</Badge>
                          ) : (
                            <Badge className="bg-leaf-50 text-leaf-700 ring-leaf-200">Dans le plafond</Badge>
                          )}
                        </td>
                      </tr>
                    ))}
                  </tbody>
                  <tfoot>
                    <tr>
                      <td className="px-6 py-3 font-semibold text-ink-900">Total général</td>
                      {multiMonth && <td />}
                      <td className="whitespace-nowrap px-3 py-3 text-right font-semibold text-ink-900">
                        {formatAmount(deductionReport.grand_total)}
                      </td>
                      <td />
                      <td className="px-6 py-3 text-right text-xs text-ink-500">
                        {deductionReport.over_limit_count > 0 &&
                          `${deductionReport.over_limit_count} dépassement${deductionReport.over_limit_count > 1 ? "s" : ""}`}
                      </td>
                    </tr>
                  </tfoot>
                </table>
              </div>
            ) : null}
          </div>
        </Card>
      </div>
    </AdminLayout>
  )
}
