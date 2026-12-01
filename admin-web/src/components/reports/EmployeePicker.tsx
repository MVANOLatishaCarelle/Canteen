import { useEffect, useId, useRef, useState, type FocusEvent, type KeyboardEvent } from "react"
import clsx from "clsx"
import { Check, Loader2, Search, X } from "lucide-react"
import { listEmployees } from "../../api/employees"
import { extractErrorMessage } from "../../api/client"
import type { Employee } from "../../api/types"

/** Au-delà, on invite à préciser la recherche plutôt que de tout charger. */
const RESULT_LIMIT = 30
const SEARCH_DELAY_MS = 250

interface EmployeePickerProps {
  value: Employee | null
  onChange: (employee: Employee | null) => void
  label?: string
}

function fullName(employee: Employee): string {
  return `${employee.first_name} ${employee.last_name}`
}

/**
 * Choix d'un employé avec recherche (nom, prénom, matricule, département ou
 * email). La recherche se fait côté serveur : la liste complète peut être
 * longue. Clavier : ↑ ↓ pour parcourir, Entrée pour choisir, Échap pour fermer.
 */
export function EmployeePicker({ value, onChange, label = "Employé" }: EmployeePickerProps) {
  const id = useId()
  const listId = `${id}-list`
  const optionId = (index: number) => `${id}-option-${index}`

  const inputRef = useRef<HTMLInputElement>(null)
  const [open, setOpen] = useState(false)
  const [query, setQuery] = useState("")
  const [results, setResults] = useState<Employee[]>([])
  const [loading, setLoading] = useState(false)
  const [error, setError] = useState<string | null>(null)
  const [activeIndex, setActiveIndex] = useState(0)

  // Seule la dernière recherche compte : une réponse lente ne doit pas
  // écraser celle de ce que l'on vient de taper.
  const requestId = useRef(0)

  useEffect(() => {
    if (!open) return

    const current = ++requestId.current
    const search = query.trim()

    const timer = window.setTimeout(
      () => {
        listEmployees({ search: search || undefined, limit: RESULT_LIMIT })
          .then((list) => {
            if (current !== requestId.current) return
            setResults(list)
            setError(null)
            setActiveIndex(0)
          })
          .catch((err) => {
            if (current === requestId.current) setError(extractErrorMessage(err, "Recherche impossible."))
          })
          .finally(() => {
            if (current === requestId.current) setLoading(false)
          })
      },
      search ? SEARCH_DELAY_MS : 0,
    )

    return () => window.clearTimeout(timer)
  }, [open, query])

  useEffect(() => {
    if (open) document.getElementById(`${id}-option-${activeIndex}`)?.scrollIntoView({ block: "nearest" })
  }, [id, open, activeIndex])

  const openList = () => {
    if (open) return
    setOpen(true)
    setLoading(true)
  }

  const close = () => {
    setOpen(false)
    setQuery("")
  }

  const select = (employee: Employee) => {
    onChange(employee)
    close()
  }

  const clear = () => {
    onChange(null)
    inputRef.current?.focus()
    openList()
  }

  const handleKeyDown = (event: KeyboardEvent<HTMLInputElement>) => {
    switch (event.key) {
      case "ArrowDown":
        event.preventDefault()
        if (!open) openList()
        else setActiveIndex((index) => Math.min(index + 1, results.length - 1))
        break
      case "ArrowUp":
        event.preventDefault()
        setActiveIndex((index) => Math.max(index - 1, 0))
        break
      case "Enter":
        if (open && results[activeIndex]) {
          event.preventDefault()
          select(results[activeIndex])
        }
        break
      case "Escape":
        if (open) {
          event.preventDefault()
          close()
        }
        break
    }
  }

  // La liste se ferme quand le focus quitte le composant (clic ailleurs, Tab).
  const handleBlur = (event: FocusEvent<HTMLDivElement>) => {
    if (!event.currentTarget.contains(event.relatedTarget as Node | null)) close()
  }

  const selectedText = value ? `${fullName(value)} (${value.employee_code})` : ""
  const showList = open && !error && results.length > 0

  return (
    <div className="relative" onBlur={handleBlur}>
      <label htmlFor={`${id}-input`} className="mb-1.5 block text-sm font-medium text-ink-700">
        {label}
      </label>

      <div className="relative">
        <Search className="pointer-events-none absolute left-3 top-1/2 h-4 w-4 -translate-y-1/2 text-ink-400" />
        <input
          ref={inputRef}
          id={`${id}-input`}
          type="text"
          role="combobox"
          autoComplete="off"
          aria-expanded={open}
          aria-controls={showList ? listId : undefined}
          aria-activedescendant={showList ? optionId(activeIndex) : undefined}
          aria-autocomplete="list"
          value={open ? query : selectedText}
          placeholder={open && value ? selectedText : "Nom, matricule ou département…"}
          onFocus={openList}
          onClick={openList}
          onChange={(event) => {
            setQuery(event.target.value)
            setLoading(true)
            if (!open) setOpen(true)
          }}
          onKeyDown={handleKeyDown}
          className="h-10 w-full rounded-lg border border-ink-200 bg-white pl-9 pr-9 text-sm text-ink-900 placeholder:text-ink-400 transition-colors focus:border-ember-500 focus:outline-none focus:ring-2 focus:ring-ember-500/30"
        />

        {open && loading ? (
          <Loader2 className="pointer-events-none absolute right-3 top-1/2 h-4 w-4 -translate-y-1/2 animate-spin text-ink-400" />
        ) : value && !open ? (
          <button
            type="button"
            onClick={clear}
            aria-label="Retirer l'employé choisi"
            className="absolute right-2 top-1/2 flex h-6 w-6 -translate-y-1/2 items-center justify-center rounded-md text-ink-400 hover:bg-ink-100 hover:text-ink-700"
          >
            <X className="h-4 w-4" />
          </button>
        ) : null}
      </div>

      {open && (
        <div
          // Garde le focus dans le champ : sinon la liste se fermerait avant le clic.
          onMouseDown={(event) => event.preventDefault()}
          className="absolute z-20 mt-1 w-full overflow-hidden rounded-lg border border-ink-200 bg-white shadow-pop"
        >
          {error ? (
            <p className="px-3 py-3 text-sm text-red-600">{error}</p>
          ) : loading && results.length === 0 ? (
            <p className="px-3 py-3 text-sm text-ink-400">Recherche…</p>
          ) : !loading && results.length === 0 ? (
            <p className="px-3 py-3 text-sm text-ink-500">
              {query.trim() ? `Aucun employé ne correspond à « ${query.trim()} ».` : "Aucun employé enregistré."}
            </p>
          ) : (
            <>
              <ul
                id={listId}
                role="listbox"
                aria-label="Employés"
                className={clsx("max-h-72 overflow-y-auto py-1", loading && "opacity-60")}
              >
                {results.map((employee, index) => {
                  const selected = value?.id === employee.id

                  return (
                    <li
                      key={employee.id}
                      id={optionId(index)}
                      role="option"
                      aria-selected={selected}
                      onClick={() => select(employee)}
                      onMouseEnter={() => setActiveIndex(index)}
                      className={clsx(
                        "flex cursor-pointer items-center gap-3 px-3 py-2 text-sm",
                        index === activeIndex && "bg-ember-50",
                      )}
                    >
                      <div className="min-w-0 flex-1">
                        <p className="truncate font-medium text-ink-900">{fullName(employee)}</p>
                        <p className="truncate text-xs text-ink-400">
                          {employee.employee_code}
                          {employee.department ? ` · ${employee.department}` : ""}
                        </p>
                      </div>
                      {!employee.is_active && (
                        <span className="shrink-0 rounded-full bg-ink-100 px-2 py-0.5 text-[11px] font-semibold text-ink-500">
                          Désactivé
                        </span>
                      )}
                      {selected && <Check className="h-4 w-4 shrink-0 text-ember-600" />}
                    </li>
                  )
                })}
              </ul>

              {results.length >= RESULT_LIMIT && (
                <p className="border-t border-ink-100 px-3 py-2 text-xs text-ink-400">
                  Seuls les {RESULT_LIMIT} premiers résultats sont affichés : précisez la recherche.
                </p>
              )}
            </>
          )}
        </div>
      )}
    </div>
  )
}
