// Miroir des tokens définis dans src/index.css — Recharts a besoin de
// valeurs hexadécimales réelles, pas de classes Tailwind ni de var(--...).
export const COLORS = {
  ember400: "#e67f4c",
  ember500: "#d9612e",
  ember600: "#bb4a20",
  ember700: "#983a1c",
  leaf400: "#78b25f",
  leaf500: "#59963f",
  leaf600: "#457831",
  leaf700: "#385f29",
  ink200: "#e2dbd3",
  ink300: "#cbbfb2",
  ink400: "#a89a89",
  ink500: "#8a7a68",
  ink700: "#584b3e",
  red400: "#f87171",
  red500: "#ef4444",
}

export const BUDGET_CATEGORY_META: Record<string, { label: string; color: string }> = {
  BREAKFAST: { label: "Petit-déjeuner", color: COLORS.ember400 },
  LUNCH: { label: "Déjeuner", color: COLORS.ember700 },
  AVOCADO: { label: "Avocat", color: COLORS.leaf500 },
}

export const ORDER_STATUS_META: Record<string, { label: string; color: string }> = {
  pending: { label: "En attente", color: COLORS.ember400 },
  confirmed: { label: "Confirmées", color: COLORS.leaf400 },
  completed: { label: "Distribuées", color: COLORS.leaf700 },
  received: { label: "Reçues", color: COLORS.ink500 },
  cancelled: { label: "Annulées", color: COLORS.red400 },
  refused: { label: "Refusées", color: COLORS.ember700 },
}
