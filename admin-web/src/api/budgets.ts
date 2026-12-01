import { api } from "./client"
import type { BudgetStatus, MonthlyBudget } from "./types"

export interface ListBudgetsParams {
  employee_id?: string
  year?: number
  month?: number
  skip?: number
  limit?: number
}

export async function listBudgets(params: ListBudgetsParams = {}): Promise<MonthlyBudget[]> {
  const { data } = await api.get<MonthlyBudget[]>("/budgets", { params })

  return data
}

const PAGE_SIZE = 200
const MAX_PAGES = 25

/**
 * Tous les plafonds correspondant au filtre, page par page : l'API en renvoie
 * au plus 200 à la fois, et « tous les mois » peut en compter davantage.
 */
export async function listAllBudgets(
  params: Omit<ListBudgetsParams, "skip" | "limit"> = {},
): Promise<MonthlyBudget[]> {
  const all: MonthlyBudget[] = []

  for (let page = 0; page < MAX_PAGES; page++) {
    const batch = await listBudgets({ ...params, skip: page * PAGE_SIZE, limit: PAGE_SIZE })
    all.push(...batch)
    if (batch.length < PAGE_SIZE) break
  }

  return all
}

export async function getBudgetStatus(
  employeeId: string,
  year?: number,
  month?: number,
): Promise<BudgetStatus> {
  const { data } = await api.get<BudgetStatus>("/budgets/status", {
    params: { employee_id: employeeId, year, month },
  })

  return data
}
