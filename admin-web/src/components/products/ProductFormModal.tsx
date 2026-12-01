import { useState, type FormEvent } from "react"
import { Modal } from "../ui/Modal"
import { TextField, SelectField } from "../ui/Field"
import { Button } from "../ui/Button"
import { createProduct, updateProduct } from "../../api/products"
import { extractErrorMessage } from "../../api/client"
import { BUDGET_CATEGORY_LABELS, BUDGET_CATEGORY_ORDER } from "../../lib/budgetCategories"
import { formatAmount } from "../../lib/format"
import type { BudgetCategory, Product, ProductCategory } from "../../api/types"

interface ProductFormModalProps {
  mode: "create" | "edit"
  product?: Product
  categories: ProductCategory[]
  defaultCategoryId?: string
  /** Prix unique du déjeuner, affiché à la place du prix pour un produit du déjeuner. */
  lunchPrice: number | null
  onClose: () => void
  onSaved: (message: string) => void
  onError: (message: string) => void
}

export function ProductFormModal({
  mode,
  product,
  categories,
  defaultCategoryId,
  lunchPrice,
  onClose,
  onSaved,
  onError,
}: ProductFormModalProps) {
  const [name, setName] = useState(product?.name ?? "")
  const [description, setDescription] = useState(product?.description ?? "")
  const [categoryId, setCategoryId] = useState(
    product?.category.id ?? defaultCategoryId ?? categories[0]?.id ?? "",
  )
  const [budgetCategory, setBudgetCategory] = useState<BudgetCategory>(
    product?.budget_category ?? "LUNCH",
  )
  const [price, setPrice] = useState(product?.price != null ? String(product.price) : "")
  const [isAvailable, setIsAvailable] = useState(product?.is_available ?? true)
  const [submitting, setSubmitting] = useState(false)

  // Le déjeuner a un prix unique pour tout le menu : ses produits n'ont pas de prix propre.
  const isLunch = budgetCategory === "LUNCH"

  const handleSubmit = async (event: FormEvent) => {
    event.preventDefault()
    setSubmitting(true)

    try {
      if (mode === "create") {
        await createProduct({
          name,
          description: description || undefined,
          category_id: categoryId,
          budget_category: budgetCategory,
          price: isLunch ? null : Number(price),
          is_available: isAvailable,
        })
        onSaved(`« ${name} » a été ajouté au catalogue.`)
      } else if (product) {
        const changes: Record<string, string | number | boolean | null> = {}

        if (name !== product.name) changes.name = name
        if (description !== (product.description ?? "")) changes.description = description || null
        if (categoryId !== product.category.id) changes.category_id = categoryId
        if (budgetCategory !== product.budget_category) changes.budget_category = budgetCategory
        // Passer au déjeuner efface le prix côté serveur : on n'en envoie pas.
        if (!isLunch && Number(price) !== product.price) changes.price = Number(price)
        if (isAvailable !== product.is_available) changes.is_available = isAvailable

        if (Object.keys(changes).length === 0) {
          onClose()
          return
        }

        await updateProduct(product.id, changes)
        onSaved("Produit mis à jour.")
      }
    } catch (err) {
      onError(extractErrorMessage(err, "Impossible d'enregistrer ce produit."))
    } finally {
      setSubmitting(false)
    }
  }

  return (
    <Modal open onClose={onClose} title={mode === "create" ? "Nouveau produit" : "Modifier le produit"} width="md">
      <form onSubmit={handleSubmit} className="space-y-4">
        <TextField
          label="Nom"
          required
          autoFocus
          value={name}
          onChange={(event) => setName(event.target.value)}
          placeholder="Café, Riz, Avocat…"
        />

        <TextField
          label="Description (facultative)"
          value={description}
          onChange={(event) => setDescription(event.target.value)}
        />

        <div className="grid grid-cols-2 gap-4">
          <SelectField
            label="Catégorie"
            required
            value={categoryId}
            onChange={(event) => setCategoryId(event.target.value)}
          >
            {categories.map((category) => (
              <option key={category.id} value={category.id}>
                {category.name}
              </option>
            ))}
          </SelectField>

          <SelectField
            label="Ligne budgétaire"
            value={budgetCategory}
            onChange={(event) => setBudgetCategory(event.target.value as BudgetCategory)}
            hint="Plafond consommé par ce produit."
          >
            {BUDGET_CATEGORY_ORDER.map((value) => (
              <option key={value} value={value}>
                {BUDGET_CATEGORY_LABELS[value]}
              </option>
            ))}
          </SelectField>
        </div>

        {isLunch ? (
          <div className="rounded-lg border border-leaf-200 bg-leaf-50 px-3 py-2.5 text-sm text-leaf-800">
            <p className="font-medium">Pas de prix à saisir</p>
            <p className="mt-0.5 text-leaf-700">
              {lunchPrice != null
                ? `Inclus dans le prix du déjeuner (${formatAmount(lunchPrice)}), qui couvre tout le menu du jour.`
                : "Inclus dans le prix du déjeuner, à définir en haut de l'onglet Produits."}
            </p>
          </div>
        ) : (
          <TextField
            label="Prix (BIF)"
            type="number"
            min={0}
            step="1"
            required
            value={price}
            onChange={(event) => setPrice(event.target.value)}
          />
        )}

        <label className="flex items-center gap-2 text-sm font-medium text-ink-700">
          <input
            type="checkbox"
            checked={isAvailable}
            onChange={(event) => setIsAvailable(event.target.checked)}
            className="h-4 w-4 rounded border-ink-300 text-ember-600 focus:ring-ember-500/30"
          />
          Disponible à la vente
        </label>

        <div className="flex justify-end gap-2 pt-2">
          <Button type="button" variant="outline" onClick={onClose} disabled={submitting}>
            Annuler
          </Button>
          <Button type="submit" loading={submitting}>
            {mode === "create" ? "Créer le produit" : "Enregistrer"}
          </Button>
        </div>
      </form>
    </Modal>
  )
}
