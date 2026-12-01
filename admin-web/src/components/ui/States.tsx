import type { ReactNode } from "react"
import { Loader2, SearchX } from "lucide-react"

export function PageSpinner() {
  return (
    <div className="flex h-72 items-center justify-center text-ink-400">
      <Loader2 className="h-7 w-7 animate-spin" />
    </div>
  )
}

export function EmptyState({
  icon,
  title,
  description,
  action,
}: {
  icon?: ReactNode
  title: string
  description?: string
  action?: ReactNode
}) {
  return (
    <div className="flex flex-col items-center justify-center gap-3 px-6 py-16 text-center">
      <div className="flex h-12 w-12 items-center justify-center rounded-full bg-ink-100 text-ink-400">
        {icon ?? <SearchX className="h-6 w-6" />}
      </div>
      <div>
        <p className="font-semibold text-ink-700">{title}</p>
        {description && <p className="mt-1 text-sm text-ink-500">{description}</p>}
      </div>
      {action}
    </div>
  )
}

export function Skeleton({ className }: { className?: string }) {
  return <div className={`animate-pulse rounded-lg bg-ink-100 ${className ?? "h-4 w-full"}`} />
}
