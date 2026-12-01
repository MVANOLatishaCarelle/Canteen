export type UserRole = "EMPLOYEE" | "MEAL_MANAGER" | "ADMIN"

export type BudgetCategory = "BREAKFAST" | "LUNCH" | "AVOCADO"

export type OrderStatus = "PENDING" | "CONFIRMED" | "COMPLETED" | "CANCELLED" | "REFUSED"

export interface User {
  id: string
  email: string
  role: UserRole
  is_active: boolean
}

export interface TokenResponse {
  access_token: string
  token_type: string
  user: User
}

export interface RoleCounts {
  employees: number
  meal_managers: number
  admins: number
}

export interface TodayMeal {
  exists: boolean
  status: string | null
  description: string | null
  product_count: number
}

export interface TodayConsumptions {
  count: number
  amount: number
}

export interface OrderStatusCounts {
  pending: number
  confirmed: number
  completed: number
  /** Distribuées dont l'employé a confirmé la réception. */
  received: number
  cancelled: number
  /** Refusées par le gestionnaire parce que trop tardives. */
  refused: number
  total: number
}

export interface DebtMonth {
  total: number
  employee_count: number
}

export interface CategoryTotal {
  category: BudgetCategory
  amount: number
  count: number
}

export interface DayTotal {
  consumed_on: string
  amount: number
  count: number
}

export interface DashboardResponse {
  generated_at: string
  currency: string
  users: RoleCounts
  meal_today: TodayMeal
  consumptions_today: TodayConsumptions
  orders_today: OrderStatusCounts
  debt_month: DebtMonth
  category_breakdown_month: CategoryTotal[]
  daily_trend_month: DayTotal[]
}

export interface Employee {
  id: string
  first_name: string
  last_name: string
  employee_code: string
  department_id: string | null
  /** Nom du département, pour l'affichage. */
  department: string | null
  phone: string | null
  email: string | null
  is_active: boolean
  role: UserRole
  /** Faux pour une personne qui mange avec son empreinte sans compte. */
  has_account: boolean
}

export interface Department {
  id: string
  name: string
  created_at: string
  updated_at: string
}

export interface Fingerprint {
  id: string
  employee_id: string
  label: string | null
  created_at: string
}

export interface ProductCategory {
  id: string
  name: string
  created_at: string
  updated_at: string
}

export interface Product {
  id: string
  name: string
  description: string | null
  category: ProductCategory
  budget_category: BudgetCategory
  /** Vide pour un produit du déjeuner : il est inclus dans le prix unique du déjeuner. */
  price: number | null
  is_available: boolean
  created_at: string
  updated_at: string
}

export interface MonthlyBudget {
  id: string
  employee: Employee
  year: number
  month: number
  breakfast_limit: number
  lunch_limit: number
  avocado_limit: number
  global_limit: number | null
  created_at: string
  updated_at: string
}

export interface BudgetLineStatus {
  category: BudgetCategory | null
  limit: number | null
  consumed: number
  remaining: number | null
  exceeded: boolean
}

export interface BudgetStatus {
  employee: Employee
  year: number
  month: number
  has_budget: boolean
  lines: BudgetLineStatus[]
  global_line: BudgetLineStatus
}

export interface CategoryTotal {
  category: BudgetCategory
  amount: number
  count: number
}

export interface DepartmentTotal {
  department: string | null
  amount: number
  count: number
}

export interface ProductTotal {
  /** Vide pour la ligne « Déjeuner » (déjeuners au prix unique, sans produit propre). */
  product_id: string | null
  product_name: string
  budget_category: BudgetCategory
  amount: number
  count: number
}

export interface DayTotal {
  consumed_on: string
  amount: number
  count: number
}

export interface MonthTotal {
  year: number
  month: number
  amount: number
  count: number
}

export interface EmployeeSplitRow {
  employee: Employee
  breakfast: number
  lunch: number
  avocado: number
  total: number
  count: number
}

export interface EmployeeReport {
  employee: Employee
  date_from: string
  date_to: string
  currency: string
  by_category: CategoryTotal[]
  by_product: ProductTotal[]
  by_day: DayTotal[]
  /** Du mois le plus récent au plus ancien, mois vides compris. */
  by_month: MonthTotal[]
  total: number
  count: number
}

/** Bornes d'une période de mois entiers (AAAA-MM, incluses). */
export interface ReportPeriodBounds {
  month_from: string
  month_to: string
  /** Vrai pour « tout l'historique » : du premier au dernier mois consommé. */
  all_months: boolean
}

export interface MonthlyReport extends ReportPeriodBounds {
  date_from: string
  date_to: string
  currency: string
  by_category: CategoryTotal[]
  by_department: DepartmentTotal[]
  by_product: ProductTotal[]
  by_day: DayTotal[]
  /** Du mois le plus récent au plus ancien, mois vides compris. */
  by_month: MonthTotal[]
  /** Un employé par ligne, cumulé sur la période. */
  rows: EmployeeSplitRow[]
  total: number
  employee_count: number
  count: number
}

/** Retenue d'un employé pour un mois de paie. */
export interface DeductionRow {
  employee: Employee
  year: number
  month: number
  breakfast: number
  lunch: number
  avocado: number
  total_to_deduct: number
  count: number
  global_limit: number | null
  over_global_limit: boolean
}

export interface DeductionReport extends ReportPeriodBounds {
  currency: string
  rows: DeductionRow[]
  grand_total: number
  employee_count: number
  over_limit_count: number
}

export interface AuditLogEntry {
  id: string
  actor_label: string
  actor_role: UserRole | null
  action: string
  description: string
  entity_type: string | null
  entity_id: string | null
  created_at: string
}

export interface ApiError {
  detail: string | { msg: string; loc?: (string | number)[] }[]
}

export interface LunchPrice {
  /** Vide tant que l'Admin ne l'a pas défini. */
  lunch_price: number | null
  currency: string
}
