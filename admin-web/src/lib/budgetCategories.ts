import type { BudgetCategory } from "../api/types"

export const BUDGET_CATEGORY_LABELS: Record<BudgetCategory, string> = {
  BREAKFAST: "Petit-déjeuner",
  LUNCH: "Déjeuner",
  AVOCADO: "Avocat",
}

export const BUDGET_CATEGORY_BADGE_CLASSES: Record<BudgetCategory, string> = {
  BREAKFAST: "bg-ember-50 text-ember-700 ring-ember-200",
  LUNCH: "bg-leaf-50 text-leaf-700 ring-leaf-200",
  AVOCADO: "bg-ink-100 text-ink-700 ring-ink-200",
}

export const BUDGET_CATEGORY_ORDER: BudgetCategory[] = ["BREAKFAST", "LUNCH", "AVOCADO"]
