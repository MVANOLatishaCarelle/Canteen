import type { ReactNode } from "react"
import clsx from "clsx"
import { ChevronDown } from "lucide-react"

function Chevron({ collapsed }: { collapsed: boolean }) {
  return (
    <ChevronDown
      aria-hidden
      className={clsx(
        "h-4 w-4 shrink-0 text-ink-400 transition-transform duration-150",
        collapsed && "-rotate-90",
      )}
    />
  )
}

const toggleFocus =
  "focus-visible:outline focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-ink-300"

interface CollapsibleCardHeaderProps {
  title: ReactNode
  /** Affiché quand la carte est dépliée. */
  subtitle?: ReactNode
  /** Remplace le sous-titre quand la carte est repliée : l'essentiel en une ligne. */
  summary?: ReactNode
  collapsed: boolean
  onToggle: () => void
  /** id du contenu replié ou déplié. */
  controls: string
  action?: ReactNode
}

/** En-tête de carte dont le titre replie ou déplie le contenu. */
export function CollapsibleCardHeader({
  title,
  subtitle,
  summary,
  collapsed,
  onToggle,
  controls,
  action,
}: CollapsibleCardHeaderProps) {
  const line = collapsed ? (summary ?? subtitle) : subtitle

  return (
    <div
      className={clsx(
        "flex items-start justify-between gap-4 px-6 py-5",
        !collapsed && "border-b border-ink-100",
      )}
    >
      <div className="min-w-0">
        <h3>
          <button
            type="button"
            onClick={onToggle}
            aria-expanded={!collapsed}
            aria-controls={controls}
            title={collapsed ? "Déplier" : "Réduire"}
            className={clsx(
              "-mx-2 -my-1 flex items-center gap-2 rounded-lg px-2 py-1 text-left font-semibold text-ink-900 transition-colors hover:bg-ink-50",
              toggleFocus,
            )}
          >
            <Chevron collapsed={collapsed} />
            {title}
          </button>
        </h3>
        {line && <p className="mt-0.5 pl-6 text-sm text-ink-500">{line}</p>}
      </div>
      {action}
    </div>
  )
}

interface CollapsibleSectionProps {
  /** id du contenu, pour aria-controls. */
  id: string
  title: ReactNode
  icon?: ReactNode
  /** Précision affichée à côté du titre, ex. « 12 employés ». */
  meta?: ReactNode
  collapsed: boolean
  onToggle: () => void
  children: ReactNode
}

/** Sous-section repliable à l'intérieur d'une carte. */
export function CollapsibleSection({ id, title, icon, meta, collapsed, onToggle, children }: CollapsibleSectionProps) {
  return (
    <section>
      <h4 className={clsx(!collapsed && "mb-2")}>
        <button
          type="button"
          onClick={onToggle}
          aria-expanded={!collapsed}
          aria-controls={id}
          title={collapsed ? "Déplier" : "Réduire"}
          className={clsx(
            // Marges négatives : le titre reste aligné sur les titres non repliables voisins.
            "-mx-1.5 -my-0.5 flex items-center gap-1.5 rounded-md px-1.5 py-0.5 text-left text-sm font-semibold text-ink-700 transition-colors hover:bg-ink-50",
            toggleFocus,
          )}
        >
          <Chevron collapsed={collapsed} />
          {icon}
          {title}
          {meta != null && <span className="font-normal text-ink-400">· {meta}</span>}
        </button>
      </h4>
      <div id={id} hidden={collapsed}>
        {children}
      </div>
    </section>
  )
}
