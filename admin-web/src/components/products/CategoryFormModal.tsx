import { useState, type FormEvent } from "react"
import { Modal } from "../ui/Modal"
import { TextField } from "../ui/Field"
import { Button } from "../ui/Button"
import { createProductCategory, updateProductCategory } from "../../api/productCategories"
import { extractErrorMessage } from "../../api/client"
import type { ProductCategory } from "../../api/types"

interface CategoryFormModalProps {
  mode: "create" | "edit"
  category?: ProductCategory
  onClose: () => void
  onSaved: (message: string) => void
  onError: (message: string) => void
}

export function CategoryFormModal({ mode, category, onClose, onSaved, onError }: CategoryFormModalProps) {
  const [name, setName] = useState(category?.name ?? "")
  const [submitting, setSubmitting] = useState(false)

  const handleSubmit = async (event: FormEvent) => {
    event.preventDefault()
    setSubmitting(true)

    try {
      if (mode === "create") {
        await createProductCategory(name)
        onSaved(`Catégorie « ${name} » créée.`)
      } else if (category) {
        if (name === category.name) {
          onClose()
          return
        }
        await updateProductCategory(category.id, name)
        onSaved("Catégorie renommée.")
      }
    } catch (err) {
      onError(extractErrorMessage(err, "Impossible d'enregistrer cette catégorie."))
    } finally {
      setSubmitting(false)
    }
  }

  return (
    <Modal open onClose={onClose} title={mode === "create" ? "Nouvelle catégorie" : "Renommer la catégorie"}>
      <form onSubmit={handleSubmit} className="space-y-4">
        <TextField
          label="Nom"
          required
          autoFocus
          value={name}
          onChange={(event) => setName(event.target.value)}
          placeholder="Petit-déjeuner, Suppléments…"
        />

        <div className="flex justify-end gap-2 pt-2">
          <Button type="button" variant="outline" onClick={onClose} disabled={submitting}>
            Annuler
          </Button>
          <Button type="submit" loading={submitting}>
            {mode === "create" ? "Créer" : "Enregistrer"}
          </Button>
        </div>
      </form>
    </Modal>
  )
}
