import type { ReactNode } from "react"
import clsx from "clsx"

interface BadgeProps {
  children: ReactNode
  className?: string
  dot?: boolean
}

export function Badge({ children, className, dot }: BadgeProps) {
  return (
    <span
      className={clsx(
        "inline-flex items-center gap-1.5 rounded-full px-2.5 py-1 text-xs font-semibold ring-1 ring-inset",
        className,
      )}
    >
      {dot && <span className="h-1.5 w-1.5 rounded-full bg-current" />}
      {children}
    </span>
  )
}

export function StatusBadge({ active }: { active: boolean }) {
  return (
    <Badge
      dot
      className={
        active
          ? "bg-leaf-50 text-leaf-700 ring-leaf-200"
          : "bg-ink-100 text-ink-500 ring-ink-200"
      }
    >
      {active ? "Actif" : "Désactivé"}
    </Badge>
  )
}
