import clsx from "clsx"

interface SegmentedControlProps<T extends string> {
  /** Nom du groupe, lu par les lecteurs d'écran. */
  label: string
  value: T
  options: readonly (readonly [T, string])[]
  onChange: (value: T) => void
}

/** Choix exclusif entre quelques options, en boutons accolés. */
export function SegmentedControl<T extends string>({ label, value, options, onChange }: SegmentedControlProps<T>) {
  return (
    <div role="group" aria-label={label} className="inline-flex rounded-lg border border-ink-200 bg-white p-0.5">
      {options.map(([option, optionLabel]) => (
        <button
          key={option}
          type="button"
          aria-pressed={value === option}
          onClick={() => onChange(option)}
          className={clsx(
            "h-8 whitespace-nowrap rounded-md px-3 text-sm font-medium transition-colors",
            value === option ? "bg-ink-900 text-white" : "text-ink-600 hover:bg-ink-50",
          )}
        >
          {optionLabel}
        </button>
      ))}
    </div>
  )
}
