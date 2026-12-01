interface TooltipEntry {
  name?: string
  value?: number
  color?: string
}

interface ChartTooltipProps {
  active?: boolean
  payload?: TooltipEntry[]
  label?: string
  formatter?: (value: number) => string
}

export function ChartTooltip({ active, payload, label, formatter }: ChartTooltipProps) {
  if (!active || !payload || payload.length === 0) return null

  return (
    <div className="rounded-xl border border-ink-200 bg-white px-3.5 py-2.5 text-sm shadow-pop">
      {label && <p className="mb-1 font-semibold text-ink-900">{label}</p>}
      {payload.map((entry, index) => (
        <div key={entry.name ?? index} className="flex items-center gap-2 text-ink-600">
          <span className="h-2 w-2 rounded-full" style={{ backgroundColor: entry.color }} />
          <span>{entry.name} :</span>
          <span className="tabular font-semibold text-ink-900">
            {formatter && typeof entry.value === "number" ? formatter(entry.value) : entry.value}
          </span>
        </div>
      ))}
    </div>
  )
}
