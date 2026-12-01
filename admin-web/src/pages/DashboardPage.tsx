import { useEffect, useState } from "react"
import {
  Area,
  AreaChart,
  Bar,
  BarChart,
  CartesianGrid,
  Cell,
  Pie,
  PieChart,
  ResponsiveContainer,
  Tooltip,
  XAxis,
  YAxis,
} from "recharts"
import {
  AlertTriangle,
  CalendarCheck,
  ChefHat,
  ClipboardList,
  RefreshCw,
  Soup,
  Users,
  Wallet,
} from "lucide-react"
import { AdminLayout } from "../components/layout/AdminLayout"
import { StatCard } from "../components/ui/StatCard"
import { Card, CardHeader } from "../components/ui/Card"
import { Button } from "../components/ui/Button"
import { PageSpinner } from "../components/ui/States"
import { ChartTooltip } from "../components/charts/ChartTooltip"
import { fetchDashboard } from "../api/dashboard"
import { extractErrorMessage } from "../api/client"
import { formatAmount, formatShortDate, monthLabel } from "../lib/format"
import { BUDGET_CATEGORY_META, COLORS, ORDER_STATUS_META } from "../lib/chartColors"
import type { DashboardResponse } from "../api/types"

const MEAL_STATUS_LABELS: Record<string, { label: string; className: string }> = {
  PUBLISHED: { label: "Publié", className: "text-leaf-600" },
  DRAFT: { label: "Brouillon", className: "text-ember-500" },
}

/** Statuts d'une commande, dans l'ordre de son cycle de vie. */
const ORDER_STATUS_KEYS = [
  "pending",
  "confirmed",
  "completed",
  "received",
  "cancelled",
  "refused",
] as const

function OrderPill({ statusKey, count }: { statusKey: keyof typeof ORDER_STATUS_META; count: number }) {
  const meta = ORDER_STATUS_META[statusKey]

  return (
    <span className="inline-flex items-center gap-1.5 rounded-full bg-ink-50 px-2 py-0.5 text-xs font-medium text-ink-600 ring-1 ring-inset ring-ink-200">
      <span className="h-1.5 w-1.5 rounded-full" style={{ backgroundColor: meta.color }} />
      {count} {meta.label.toLowerCase()}
    </span>
  )
}

export function DashboardPage() {
  const [data, setData] = useState<DashboardResponse | null>(null)
  const [error, setError] = useState<string | null>(null)
  const [loading, setLoading] = useState(true)

  const load = () => {
    setLoading(true)
    setError(null)

    fetchDashboard()
      .then(setData)
      .catch((err) => setError(extractErrorMessage(err, "Impossible de charger le dashboard.")))
      .finally(() => setLoading(false))
  }

  useEffect(load, [])

  const today = new Date()

  return (
    <AdminLayout
      title="Dashboard"
      description="Vue d'ensemble de l'activité du restaurant."
    >
      {loading && <PageSpinner />}

      {!loading && error && (
        <Card className="flex flex-col items-center gap-3 px-6 py-14 text-center">
          <AlertTriangle className="h-8 w-8 text-red-500" />
          <p className="font-semibold text-ink-700">{error}</p>
          <Button variant="outline" size="sm" onClick={load}>
            <RefreshCw className="h-4 w-4" />
            Réessayer
          </Button>
        </Card>
      )}

      {!loading && !error && data && (
        <div className="space-y-6">
          {/* KPI */}
          <div className="grid grid-cols-1 gap-4 sm:grid-cols-2 lg:grid-cols-4">
            <StatCard
              label="Total employés"
              value={data.users.employees}
              icon={<Users className="h-4 w-4" />}
              accent="ink"
              footnote="Comptes actifs et désactivés"
            />
            <StatCard
              label="Total gestionnaires de repas"
              value={data.users.meal_managers}
              icon={<ChefHat className="h-4 w-4" />}
              accent="leaf"
              footnote={`${data.users.admins} administrateur${data.users.admins > 1 ? "s" : ""} par ailleurs`}
            />
            <StatCard
              label="Repas aujourd'hui"
              value={
                data.meal_today.exists ? (
                  <span className={MEAL_STATUS_LABELS[data.meal_today.status ?? ""]?.className}>
                    {MEAL_STATUS_LABELS[data.meal_today.status ?? ""]?.label ?? data.meal_today.status}
                  </span>
                ) : (
                  <span className="text-ink-300">Aucun</span>
                )
              }
              icon={<CalendarCheck className="h-4 w-4" />}
              accent="ember"
              footnote={
                data.meal_today.exists
                  ? `${data.meal_today.product_count} produit${data.meal_today.product_count > 1 ? "s" : ""} au menu`
                  : "Rien de programmé pour aujourd'hui"
              }
            />
            <StatCard
              label="Commandes du jour"
              value={data.orders_today.total}
              icon={<ClipboardList className="h-4 w-4" />}
              accent="ink"
              footnote={
                data.orders_today.total > 0 ? (
                  <div className="flex flex-wrap gap-1.5">
                    {ORDER_STATUS_KEYS
                      .filter((key) => data.orders_today[key] > 0)
                      .map((key) => (
                        <OrderPill key={key} statusKey={key} count={data.orders_today[key]} />
                      ))}
                  </div>
                ) : (
                  "Aucune commande aujourd'hui"
                )
              }
            />
            <StatCard
              label="Consommations aujourd'hui"
              value={data.consumptions_today.count}
              icon={<Soup className="h-4 w-4" />}
              accent="ember"
              footnote="Repas enregistrés au comptoir"
            />
            <StatCard
              label="Montant consommé"
              value={formatAmount(data.consumptions_today.amount, data.currency)}
              icon={<Wallet className="h-4 w-4" />}
              accent="ember"
              footnote={
                data.consumptions_today.count > 0
                  ? `≈ ${formatAmount(
                      data.consumptions_today.amount / data.consumptions_today.count,
                      data.currency,
                    )} en moyenne`
                  : "Aujourd'hui"
              }
            />
            <StatCard
              label="Dettes du mois"
              value={formatAmount(data.debt_month.total, data.currency)}
              icon={<Wallet className="h-4 w-4" />}
              accent="leaf"
              footnote={`${data.debt_month.employee_count} employé${data.debt_month.employee_count > 1 ? "s" : ""} · ${monthLabel(today.getFullYear(), today.getMonth() + 1)}`}
            />
          </div>

          {/* Tendance du mois */}
          <Card>
            <CardHeader
              title="Tendance des consommations"
              subtitle={`Montant consommé par jour — ${monthLabel(today.getFullYear(), today.getMonth() + 1)}`}
            />
            <div className="h-72 px-4 py-5">
              {data.daily_trend_month.length === 0 ? (
                <div className="flex h-full items-center justify-center text-sm text-ink-400">
                  Aucune consommation ce mois-ci.
                </div>
              ) : (
                <ResponsiveContainer width="100%" height="100%">
                  <AreaChart data={data.daily_trend_month} margin={{ left: 8, right: 16, top: 8 }}>
                    <defs>
                      <linearGradient id="trendFill" x1="0" y1="0" x2="0" y2="1">
                        <stop offset="0%" stopColor={COLORS.ember500} stopOpacity={0.35} />
                        <stop offset="100%" stopColor={COLORS.ember500} stopOpacity={0} />
                      </linearGradient>
                    </defs>
                    <CartesianGrid stroke={COLORS.ink200} vertical={false} />
                    <XAxis
                      dataKey="consumed_on"
                      tickFormatter={formatShortDate}
                      tick={{ fill: COLORS.ink500, fontSize: 12 }}
                      axisLine={{ stroke: COLORS.ink200 }}
                      tickLine={false}
                    />
                    <YAxis
                      tick={{ fill: COLORS.ink500, fontSize: 12 }}
                      axisLine={false}
                      tickLine={false}
                      width={48}
                    />
                    <Area
                      type="monotone"
                      dataKey="amount"
                      name="Montant"
                      stroke={COLORS.ember600}
                      strokeWidth={2.5}
                      fill="url(#trendFill)"
                      dot={false}
                      activeDot={{ r: 5, fill: COLORS.ember600, strokeWidth: 0 }}
                    />
                    <Tooltip
                      content={
                        <ChartTooltip formatter={(value) => formatAmount(value, data.currency)} />
                      }
                      labelFormatter={(value) => formatShortDate(String(value))}
                    />
                  </AreaChart>
                </ResponsiveContainer>
              )}
            </div>
          </Card>

          <div className="grid grid-cols-1 gap-6 lg:grid-cols-2">
            <Card>
              <CardHeader
                title="Consommation par catégorie"
                subtitle={monthLabel(today.getFullYear(), today.getMonth() + 1)}
              />
              <div className="h-64 px-4 py-5">
                <ResponsiveContainer width="100%" height="100%">
                  <BarChart
                    data={data.category_breakdown_month.map((row) => ({
                      ...row,
                      label: BUDGET_CATEGORY_META[row.category]?.label ?? row.category,
                    }))}
                    layout="vertical"
                    margin={{ left: 8, right: 24 }}
                  >
                    <CartesianGrid stroke={COLORS.ink200} horizontal={false} />
                    <XAxis
                      type="number"
                      tick={{ fill: COLORS.ink500, fontSize: 12 }}
                      axisLine={false}
                      tickLine={false}
                    />
                    <YAxis
                      type="category"
                      dataKey="label"
                      tick={{ fill: COLORS.ink700, fontSize: 13, fontWeight: 600 }}
                      axisLine={false}
                      tickLine={false}
                      width={110}
                    />
                    <Tooltip
                      cursor={{ fill: COLORS.ink200, opacity: 0.3 }}
                      content={<ChartTooltip formatter={(value) => formatAmount(value, data.currency)} />}
                    />
                    <Bar dataKey="amount" name="Montant" radius={[0, 6, 6, 0]} barSize={28}>
                      {data.category_breakdown_month.map((row) => (
                        <Cell key={row.category} fill={BUDGET_CATEGORY_META[row.category]?.color} />
                      ))}
                    </Bar>
                  </BarChart>
                </ResponsiveContainer>
              </div>
            </Card>

            <Card>
              <CardHeader title="Commandes du jour" subtitle="Répartition par statut" />
              <div className="flex h-64 items-center gap-4 px-4 py-5">
                {data.orders_today.total === 0 ? (
                  <div className="flex h-full w-full items-center justify-center text-sm text-ink-400">
                    Aucune commande aujourd'hui.
                  </div>
                ) : (
                  <>
                    <ResponsiveContainer width="55%" height="100%">
                      <PieChart>
                        <Pie
                          data={ORDER_STATUS_KEYS
                            .filter((key) => data.orders_today[key] > 0)
                            .map((key) => ({
                              key,
                              name: ORDER_STATUS_META[key].label,
                              value: data.orders_today[key],
                            }))}
                          dataKey="value"
                          nameKey="name"
                          innerRadius={55}
                          outerRadius={80}
                          paddingAngle={3}
                          strokeWidth={0}
                        >
                          {ORDER_STATUS_KEYS
                            .filter((key) => data.orders_today[key] > 0)
                            .map((key) => (
                              <Cell key={key} fill={ORDER_STATUS_META[key].color} />
                            ))}
                        </Pie>
                        <Tooltip content={<ChartTooltip />} />
                      </PieChart>
                    </ResponsiveContainer>
                    <div className="flex-1 space-y-2.5">
                      {ORDER_STATUS_KEYS.map((key) => (
                        <div key={key} className="flex items-center justify-between text-sm">
                          <span className="flex items-center gap-2 text-ink-600">
                            <span
                              className="h-2.5 w-2.5 rounded-full"
                              style={{ backgroundColor: ORDER_STATUS_META[key].color }}
                            />
                            {ORDER_STATUS_META[key].label}
                          </span>
                          <span className="tabular font-semibold text-ink-900">
                            {data.orders_today[key]}
                          </span>
                        </div>
                      ))}
                    </div>
                  </>
                )}
              </div>
            </Card>
          </div>
        </div>
      )}
    </AdminLayout>
  )
}
