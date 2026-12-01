import { api } from "./client"
import { monthBounds, parseMonthKey } from "../lib/format"
import type { DeductionReport, EmployeeReport, MonthlyReport } from "./types"

/**
 * Période d'un rapport : un mois, plusieurs mois consécutifs (bornes
 * incluses), ou tout l'historique. Les mois sont au format "AAAA-MM".
 */
export type ReportPeriod =
  | { mode: "month"; month: string }
  | { mode: "range"; from: string; to: string }
  | { mode: "all" }

/** Paramètres des rapports mensuel et de déduction. */
function monthPeriodParams(period: ReportPeriod): Record<string, unknown> {
  switch (period.mode) {
    case "month": {
      const parsed = parseMonthKey(period.month)
      return parsed ? { year: parsed.year, month: parsed.month } : {}
    }
    case "range":
      return { month_from: period.from, month_to: period.to }
    case "all":
      return { all_months: true }
  }
}

/** Paramètres du rapport par employé, qui travaille sur des dates. */
function employeePeriodParams(period: ReportPeriod): Record<string, unknown> {
  if (period.mode === "all") return { all_months: true }

  const first = parseMonthKey(period.mode === "month" ? period.month : period.from)
  const last = parseMonthKey(period.mode === "month" ? period.month : period.to)
  if (!first || !last) return {}

  return {
    date_from: monthBounds(first.year, first.month).dateFrom,
    date_to: monthBounds(last.year, last.month).dateTo,
  }
}

/** Suffixe des fichiers exportés : "2026-11", "2026-08-au-2026-11" ou "tout". */
function periodSlug(period: ReportPeriod): string {
  switch (period.mode) {
    case "month":
      return period.month
    case "range":
      return period.from === period.to ? period.from : `${period.from}-au-${period.to}`
    case "all":
      return "tout"
  }
}

export async function fetchEmployeeReport(employeeId: string, period: ReportPeriod): Promise<EmployeeReport> {
  const { data } = await api.get<EmployeeReport>("/reports/by-employee", {
    params: { employee_id: employeeId, ...employeePeriodParams(period) },
  })

  return data
}

export async function fetchMonthlyReport(period: ReportPeriod): Promise<MonthlyReport> {
  const { data } = await api.get<MonthlyReport>("/reports/monthly", { params: monthPeriodParams(period) })

  return data
}

export async function fetchDeductionReport(period: ReportPeriod): Promise<DeductionReport> {
  const { data } = await api.get<DeductionReport>("/reports/deductions", { params: monthPeriodParams(period) })

  return data
}

async function downloadCsv(url: string, params: Record<string, unknown>, filename: string): Promise<void> {
  const { data } = await api.get<Blob>(url, { params, responseType: "blob" })

  const objectUrl = URL.createObjectURL(data)
  const link = document.createElement("a")
  link.href = objectUrl
  link.download = filename
  document.body.appendChild(link)
  link.click()
  link.remove()
  URL.revokeObjectURL(objectUrl)
}

export function downloadEmployeeReportCsv(
  employeeId: string,
  employeeCode: string,
  period: ReportPeriod,
): Promise<void> {
  return downloadCsv(
    "/reports/by-employee/export",
    { employee_id: employeeId, ...employeePeriodParams(period) },
    `rapport-${employeeCode}-${periodSlug(period)}.csv`,
  )
}

export function downloadMonthlyReportCsv(period: ReportPeriod): Promise<void> {
  return downloadCsv(
    "/reports/monthly/export",
    monthPeriodParams(period),
    `rapport-mensuel-${periodSlug(period)}.csv`,
  )
}

export function downloadDeductionReportCsv(period: ReportPeriod): Promise<void> {
  return downloadCsv(
    "/reports/deductions/export",
    monthPeriodParams(period),
    `rapport-deductions-${periodSlug(period)}.csv`,
  )
}
