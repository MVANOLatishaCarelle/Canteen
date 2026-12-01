const numberFormatter = new Intl.NumberFormat("fr-FR")

export function formatAmount(amount: number, currency = "BIF"): string {
  return `${numberFormatter.format(Math.round(amount))} ${currency}`
}

export function formatNumber(value: number): string {
  return numberFormatter.format(value)
}

export function formatDate(iso: string): string {
  return new Date(iso).toLocaleDateString("fr-FR", {
    weekday: "long",
    day: "numeric",
    month: "long",
  })
}

export function formatShortDate(iso: string): string {
  return new Date(iso).toLocaleDateString("fr-FR", {
    day: "2-digit",
    month: "2-digit",
  })
}

export function formatDateTime(iso: string): string {
  return new Date(iso).toLocaleString("fr-FR", {
    day: "2-digit",
    month: "2-digit",
    year: "numeric",
    hour: "2-digit",
    minute: "2-digit",
  })
}

export function initials(email: string): string {
  const name = email.split("@")[0]
  const parts = name.split(/[._-]/).filter(Boolean)

  if (parts.length >= 2) {
    return (parts[0][0] + parts[1][0]).toUpperCase()
  }

  return name.slice(0, 2).toUpperCase()
}

export function monthLabel(year: number, month: number): string {
  return new Date(year, month - 1, 1).toLocaleDateString("fr-FR", {
    month: "long",
    year: "numeric",
  })
}

function toIsoDate(date: Date): string {
  const year = date.getFullYear()
  const month = String(date.getMonth() + 1).padStart(2, "0")
  const day = String(date.getDate()).padStart(2, "0")
  return `${year}-${month}-${day}`
}

/** Premier et dernier jour du mois, au format ISO (YYYY-MM-DD). */
export function monthBounds(year: number, month: number): { dateFrom: string; dateTo: string } {
  return {
    dateFrom: toIsoDate(new Date(year, month - 1, 1)),
    dateTo: toIsoDate(new Date(year, month, 0)),
  }
}

/** (2026, 8) -> "2026-08", le format des champs `<input type="month">`. */
export function monthKey(year: number, month: number): string {
  return `${year}-${String(month).padStart(2, "0")}`
}

/** "2026-08" -> { year: 2026, month: 8 } ; null si la valeur est mal formée. */
export function parseMonthKey(key: string): { year: number; month: number } | null {
  const match = /^(\d{4})-(\d{2})$/.exec(key)
  if (!match) return null

  const year = Number(match[1])
  const month = Number(match[2])
  if (month < 1 || month > 12) return null

  return { year, month }
}

/** "2026-08" décalé de `delta` mois (négatif pour reculer). */
export function shiftMonthKey(key: string, delta: number): string {
  const parsed = parseMonthKey(key)
  if (!parsed) return key

  const date = new Date(parsed.year, parsed.month - 1 + delta, 1)
  return monthKey(date.getFullYear(), date.getMonth() + 1)
}

/** Libellé d'un mois donné sous forme "AAAA-MM" (ex. « août 2026 »). */
export function monthKeyLabel(key: string): string {
  const parsed = parseMonthKey(key)
  return parsed ? monthLabel(parsed.year, parsed.month) : key
}
