import type { ReactNode } from "react"
import clsx from "clsx"
import { Card } from "./Card"

type Accent = "ember" | "leaf" | "ink"

const ICON_CLASSES: Record<Accent, string> = {
  ember: "bg-ember-100 text-ember-700",
  leaf: "bg-leaf-100 text-leaf-700",
  ink: "bg-ink-100 text-ink-700",
}

interface StatCardProps {
  label: string
  value: ReactNode
  icon: ReactNode
  accent?: Accent
  footnote?: ReactNode
}

export function StatCard({ label, value, icon, accent = "ink", footnote }: StatCardProps) {
  return (
    <Card className="flex flex-col gap-4 p-5">
      <div className="flex items-center justify-between">
        <span className="text-xs font-semibold uppercase tracking-wide text-ink-500">
          {label}
        </span>
        <div className={clsx("flex h-9 w-9 items-center justify-center rounded-full", ICON_CLASSES[accent])}>
          {icon}
        </div>
      </div>
      <p className="tabular font-display text-3xl font-medium italic text-ink-900">{value}</p>
      {footnote && <div className="text-sm text-ink-500">{footnote}</div>}
    </Card>
  )
}
