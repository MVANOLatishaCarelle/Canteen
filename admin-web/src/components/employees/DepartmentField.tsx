import { useEffect, useRef, useState, type KeyboardEvent } from "react"
import { Check, ChevronDown, Loader2, Plus, X } from "lucide-react"
import { createDepartment, listDepartments } from "../../api/departments"
import { extractErrorMessage } from "../../api/client"
import type { Department } from "../../api/types"

interface DepartmentFieldProps {
  value: string
  onChange: (departmentId: string) => void
}

const control =
  "h-10 w-full rounded-lg border border-ink-200 bg-white px-3 text-sm text-ink-900 placeholder:text-ink-400 transition-colors focus:border-ember-500 focus:outline-none focus:ring-2 focus:ring-ember-500/30"

const iconButton =
  "flex h-10 w-10 shrink-0 items-center justify-center rounded-lg border border-ink-200 bg-white text-ink-500 transition-colors hover:border-ember-300 hover:text-ember-600 disabled:opacity-50"

/** Liste déroulante des départements, avec un bouton « + » pour en ajouter un. */
export function DepartmentField({ value, onChange }: DepartmentFieldProps) {
  const [departments, setDepartments] = useState<Department[]>([])
  const [loading, setLoading] = useState(true)
  const [adding, setAdding] = useState(false)
  const [newName, setNewName] = useState("")
  const [saving, setSaving] = useState(false)
  const [error, setError] = useState<string | null>(null)
  const newNameInput = useRef<HTMLInputElement>(null)

  useEffect(() => {
    listDepartments()
      .then(setDepartments)
      .catch((err) => setError(extractErrorMessage(err, "Impossible de charger les départements.")))
      .finally(() => setLoading(false))
  }, [])

  useEffect(() => {
    if (adding) newNameInput.current?.focus()
  }, [adding])

  const cancelAdd = () => {
    setAdding(false)
    setNewName("")
    setError(null)
  }

  const handleAdd = async () => {
    const name = newName.trim()
    if (name.length < 2) {
      setError("Le nom doit contenir au moins 2 caractères.")
      return
    }

    setSaving(true)
    setError(null)

    try {
      const created = await createDepartment(name)
      setDepartments((current) =>
        [...current, created].sort((a, b) => a.name.localeCompare(b.name, "fr")),
      )
      onChange(created.id)
      cancelAdd()
    } catch (err) {
      setError(extractErrorMessage(err, "Impossible d'ajouter ce département."))
    } finally {
      setSaving(false)
    }
  }

  // Entrée valide l'ajout au lieu d'envoyer le formulaire de l'employé.
  const handleKeyDown = (event: KeyboardEvent<HTMLInputElement>) => {
    if (event.key === "Enter") {
      event.preventDefault()
      void handleAdd()
    } else if (event.key === "Escape") {
      event.preventDefault()
      event.stopPropagation()
      cancelAdd()
    }
  }

  return (
    <div>
      <span className="mb-1.5 block text-sm font-medium text-ink-700">Département</span>

      {adding ? (
        <div className="flex gap-2">
          <input
            ref={newNameInput}
            value={newName}
            onChange={(event) => setNewName(event.target.value)}
            onKeyDown={handleKeyDown}
            placeholder="Nouveau département"
            maxLength={100}
            className={control}
          />
          <button
            type="button"
            onClick={handleAdd}
            disabled={saving}
            title="Ajouter"
            aria-label="Ajouter le département"
            className={iconButton}
          >
            {saving ? <Loader2 className="h-4 w-4 animate-spin" /> : <Check className="h-4 w-4" />}
          </button>
          <button
            type="button"
            onClick={cancelAdd}
            disabled={saving}
            title="Annuler"
            aria-label="Annuler l'ajout"
            className={iconButton}
          >
            <X className="h-4 w-4" />
          </button>
        </div>
      ) : (
        <div className="flex gap-2">
          <div className="relative w-full">
            <select
              aria-label="Département"
              value={value}
              onChange={(event) => onChange(event.target.value)}
              disabled={loading}
              className={`${control} appearance-none pr-9`}
            >
              <option value="">{loading ? "Chargement…" : "Aucun"}</option>
              {departments.map((department) => (
                <option key={department.id} value={department.id}>
                  {department.name}
                </option>
              ))}
            </select>
            <ChevronDown className="pointer-events-none absolute right-3 top-1/2 h-4 w-4 -translate-y-1/2 text-ink-400" />
          </div>
          <button
            type="button"
            onClick={() => setAdding(true)}
            title="Ajouter un département"
            aria-label="Ajouter un département"
            className={iconButton}
          >
            <Plus className="h-4 w-4" />
          </button>
        </div>
      )}

      {error && <span className="mt-1.5 block text-sm text-red-600">{error}</span>}
    </div>
  )
}
